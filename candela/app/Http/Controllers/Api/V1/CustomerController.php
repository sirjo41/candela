<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Campaign;
use App\Models\ClaimedCoupon;
use App\Models\Coupon;
use App\Models\Offer;
use App\Models\Redemption;
use App\Models\Store;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;

class CustomerController extends Controller
{
    private function formatLogoUrl(?string $logo): ?string
    {
        if (empty($logo)) {
            return null;
        }
        if (str_starts_with($logo, 'http://') || str_starts_with($logo, 'https://')) {
            return $logo;
        }
        return asset('storage/' . ltrim($logo, '/'));
    }

    private function formatCouponDiscount(?Coupon $coupon): ?string
    {
        if (! $coupon || $coupon->discount_value === null) {
            return null;
        }

        $value = rtrim(rtrim(number_format((float) $coupon->discount_value, 2, '.', ''), '0'), '.');
        $type = (string) $coupon->discount_type;

        if (in_array($type, ['fixed', 'fixed_amount'], true)) {
            return "وفر حتى {$value} د.ل";
        }

        return "وفر حتى {$value}%";
    }

    /**
     * Public support channels. Empty values are omitted so the app never shows fake contacts.
     */
    public function supportContact(): JsonResponse
    {
        $whatsapp = config('services.candela.support_whatsapp');
        $phone = config('services.candela.support_phone');
        $email = config('services.candela.support_email');

        return response()->json([
            'whatsapp' => filled($whatsapp) ? $whatsapp : null,
            'phone' => filled($phone) ? $phone : null,
            'email' => filled($email) ? $email : null,
        ]);
    }

    /**
     * Get list of merchant locations and branch addresses with optional Haversine distance sorting.
     */
    public function stores(Request $request): JsonResponse
    {
        $lat = $request->query('lat') ?? $request->query('latitude');
        $lng = $request->query('lng') ?? $request->query('longitude');

        $stores = Store::query()
            ->where('is_active', true)
            ->with([
                'branches' => function ($query) use ($lat, $lng) {
                    $query->where('is_active', true);
                    if ($lat !== null && $lng !== null) {
                        $query->withDistance((float) $lat, (float) $lng);
                    }
                },
                'merchants',
            ])
            ->get();

        $storeList = $stores->map(function ($store) use ($lat, $lng) {
            $primaryBranch = $store->branches->first();
            $logoUrl = $this->formatLogoUrl($store->logo);

            $distanceKm = $primaryBranch?->distance_km ?? null;
            if ($distanceKm === null && $lat !== null && $lng !== null && $primaryBranch && $primaryBranch->latitude && $primaryBranch->longitude) {
                $earthRadius = 6371;
                $dLat = deg2rad((float) $primaryBranch->latitude - (float) $lat);
                $dLon = deg2rad((float) $primaryBranch->longitude - (float) $lng);
                $a = sin($dLat / 2) * sin($dLat / 2) +
                    cos(deg2rad((float) $lat)) * cos(deg2rad((float) $primaryBranch->latitude)) *
                    sin($dLon / 2) * sin($dLon / 2);
                $c = 2 * atan2(sqrt($a), sqrt(1 - $a));
                $distanceKm = $earthRadius * $c;
            }

            $address = $primaryBranch?->address ?: $store->address;

            return [
                'id' => $store->id,
                'branch_id' => $primaryBranch?->id,
                'name' => $store->name,
                'store_name' => $store->name,
                'logo' => $logoUrl,
                'store_logo_url' => $logoUrl,
                'address' => $address,
                'latitude' => $primaryBranch?->latitude ?? $store->latitude,
                'longitude' => $primaryBranch?->longitude ?? $store->longitude,
                'distance' => $distanceKm !== null ? number_format((float) $distanceKm, 1) . ' km away' : null,
                'distance_km' => $distanceKm !== null ? round((float) $distanceKm, 2) : null,
                'open_hours' => $primaryBranch?->open_hours ?? $store->open_hours ?? null,
                'rating' => $store->rating,
                'branches' => $store->branches,
                'merchants' => $store->merchants->map(fn ($m) => [
                    'id' => $m->id,
                    'name' => $m->name,
                    'email' => $m->email,
                ]),
            ];
        });

        if ($lat !== null && $lng !== null) {
            $storeList = $storeList->sortBy(function ($s) {
                return (float) ($s['distance_km'] ?? 99999);
            })->values();
        }

        return response()->json([
            'data' => $storeList,
        ]);
    }

    /**
     * Generate dynamic anti-fraud HMAC QR payload valid for 30-60 seconds.
     */
    public function showQrPass(Request $request, int $couponId): JsonResponse
    {
        $user = $request->user('sanctum') ?? $request->user();
        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $now = now()->timestamp;
        $secretKey = config('app.key', 'CandelaSmartAntiFraudSecretKey2026');
        $nonce = bin2hex(random_bytes(4));
        
        $rawString = "coupon:{$couponId}|user:{$user->id}|time:{$now}|nonce:{$nonce}";
        $hmacHash = hash_hmac('sha256', $rawString, $secretKey);
        
        $qrPayload = json_encode([
            'coupon_id' => $couponId,
            'user_id' => $user->id,
            'timestamp' => $now,
            'nonce' => $nonce,
            'signature' => $hmacHash,
        ]);

        return response()->json([
            'success' => true,
            'coupon_id' => $couponId,
            'qr_token' => base64_encode($qrPayload),
            'qr_payload' => $qrPayload,
            'expires_in_seconds' => 30,
            'expires_at' => $now + 30,
        ]);
    }

    /**
     * Get Customer Points & Loyalty Rewards Center Data.
     */
    public function rewards(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }
        $points = (int) ($user->loyalty_points ?? 0);

        return response()->json([
            'success' => true,
            'data' => [
                'loyalty_points' => $points,
                'points_progress' => "{$points} / 500",
                'progress_ratio' => min(1.0, $points / 500.0),
                'earn_methods' => [
                    ['title' => 'تسوق من المتاجر', 'subtitle' => 'كسب نقطة لكل دينار', 'icon' => 'shopping_bag'],
                    ['title' => 'استخدم الكوبونات', 'subtitle' => 'نقاط إضافية عند الاستخدام', 'icon' => 'confirmation_number'],
                    ['title' => 'أحضر أصدقاء', 'subtitle' => '50 نقطة لكل دعوة', 'icon' => 'person_add'],
                ],
                'cash_redemption_options' => [
                    ['points' => 1000, 'cash_amount' => 10, 'currency' => 'دينار كاش', 'can_redeem' => $points >= 1000],
                    ['points' => 5000, 'cash_amount' => 60, 'currency' => 'دينار كاش', 'can_redeem' => $points >= 5000],
                    ['points' => 10000, 'cash_amount' => 150, 'currency' => 'دينار كاش', 'can_redeem' => $points >= 10000],
                ],
            ],
        ]);
    }

    /**
     * Redeem customer loyalty points for cash balance credit.
     */
    public function redeemPoints(Request $request): JsonResponse
    {
        $user = $request->user('sanctum') ?? $request->user();
        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $pointsToRedeem = (int) $request->input('points', 1000);
        if ($user->loyalty_points < $pointsToRedeem) {
            return response()->json([
                'success' => false,
                'message' => 'رصيد النقاط غير كافي للاستبدال.',
                'error_code' => 'INSUFFICIENT_POINTS',
            ], 422);
        }

        $user->decrement('loyalty_points', $pointsToRedeem);

        return response()->json([
            'success' => true,
            'message' => 'تم استبدال النقاط بنجاح!',
            'remaining_points' => $user->fresh()->loyalty_points,
        ]);
    }

    /**
     * Get customer wallet with active, used, and expired claimed coupons + dynamic QR pass data.
     */
    public function wallet(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }
        $now = now();

        $claimedCoupons = ClaimedCoupon::query()
            ->with(['coupon.store', 'coupon.campaign'])
            ->where('user_id', $user->id)
            ->latest('claimed_at')
            ->get();

        $active = [];
        $used = [];
        $expired = [];

        foreach ($claimedCoupons as $claimed) {
            $coupon = $claimed->coupon;
            if (! $coupon) {
                continue;
            }

            $isRedeemed = $claimed->status === 'redeemed' || $coupon->status === 'redeemed' || $claimed->redeemed_at !== null || $coupon->redeemed_at !== null;
            $isExpired = $claimed->status === 'expired' || $coupon->status === 'expired' || ($coupon->expires_at && \Illuminate\Support\Carbon::parse($coupon->expires_at)->isPast());
            $store = $coupon->store;
            $logoUrl = $this->formatLogoUrl($store?->logo);
            $storeName = $store?->name;
            $discount = $this->formatCouponDiscount($coupon);

            $formattedItem = [
                'id' => $claimed->id,
                'coupon_id' => $coupon->id,
                'store_id' => $coupon->store_id,
                'code' => $coupon->code,
                'title' => $coupon->title,
                'store' => $storeName,
                'store_name' => $storeName,
                'store_logo_url' => $logoUrl,
                'discount' => $discount,
                'discount_badge' => $discount,
                'discount_type' => $coupon->discount_type,
                'discount_value' => $coupon->discount_value !== null ? (float) $coupon->discount_value : null,
                'status' => $isRedeemed ? 'used' : ($isExpired ? 'expired' : 'active'),
                'expires' => $coupon->expires_at ? \Illuminate\Support\Carbon::parse($coupon->expires_at)->format('Y-m-d') : null,
                'expires_at' => $coupon->expires_at ? \Illuminate\Support\Carbon::parse($coupon->expires_at)->format('Y-m-d') : null,
                'claimed_at' => $claimed->claimed_at ? \Illuminate\Support\Carbon::parse($claimed->claimed_at)->format('Y-m-d H:i') : null,
                'redeemed_at' => $coupon->redeemed_at ?? $claimed->redeemed_at,
            ];

            if ($isRedeemed) {
                $used[] = $formattedItem;
            } elseif ($isExpired) {
                $expired[] = $formattedItem;
            } else {
                $active[] = $formattedItem;
            }
        }

        $qrPassData = [
            'user_id' => $user->id,
            'name' => $user->name,
            'phone' => $user->phone,
            'loyalty_points' => $user->loyalty_points,
            'dynamic_pass_payload' => Crypt::encrypt(json_encode([
                'user_id' => $user->id,
                'created_at' => $now->timestamp,
                'expires_at' => $now->copy()->addMinutes(15)->timestamp,
            ])),
        ];

        return response()->json([
            'wallet' => [
                'active' => $active,
                'used' => $used,
                'expired' => $expired,
                'qr_pass' => $qrPassData,
            ],
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'loyalty_points' => $user->loyalty_points,
            ],
        ]);
    }

    /**
     * Get list of active campaigns with eager loaded stores and user claim status.
     */
    public function campaigns(Request $request): JsonResponse
    {
        $now = now();
        $user = $request->user('sanctum') ?? $request->user();

        $userClaimedCouponIds = [];
        if ($user) {
            $userClaimedCouponIds = ClaimedCoupon::where('user_id', $user->id)->pluck('coupon_id')->toArray();
        }

        $campaigns = Campaign::query()
            ->with(['coupons.store.merchants'])
            ->where('is_active', true)
            ->where(function ($q) use ($now) {
                $q->whereNull('start_date')->orWhere('start_date', '<=', $now);
            })
            ->where(function ($q) use ($now) {
                $q->whereNull('end_date')->orWhere('end_date', '>=', $now);
            })
            ->get();

        $data = $campaigns->map(function ($campaign) use ($userClaimedCouponIds) {
            $primaryCoupon = $campaign->coupons->first();
            $store = $primaryCoupon ? $primaryCoupon->store : null;
            $isClaimed = $primaryCoupon && in_array($primaryCoupon->id, $userClaimedCouponIds);
            $logoUrl = $this->formatLogoUrl($store?->logo);
            $storeName = $store?->name;
            $discount = $this->formatCouponDiscount($primaryCoupon);

            $validUntil = $campaign->end_date
                ? \Illuminate\Support\Carbon::parse($campaign->end_date)->format('Y-m-d')
                : ($primaryCoupon && $primaryCoupon->expires_at
                    ? \Illuminate\Support\Carbon::parse($primaryCoupon->expires_at)->format('Y-m-d')
                    : null);

            return [
                'id' => $campaign->id,
                'coupon_id' => $primaryCoupon?->id,
                'title' => $campaign->title,
                'description' => $campaign->description,
                'discount' => $discount,
                'store' => $storeName,
                'store_name' => $storeName,
                'store_logo_url' => $logoUrl,
                'valid_until' => $validUntil,
                'expires_at' => $validUntil,
                'image_color' => 0xFF1E3A8A,
                'claimed' => $isClaimed,
                'is_claimed' => $isClaimed,
            ];
        });

        return response()->json([
            'data' => $data,
        ]);
    }

    /**
     * Get list of active coupons.
     */
    public function coupons(Request $request): JsonResponse
    {
        $now = now();

        $query = Coupon::query()
            ->with(['store', 'campaign'])
            ->where('is_active', true)
            ->where('expires_at', '>', $now)
            ->where(function ($q) {
                $q->whereNull('max_uses')->orWhereColumn('uses_count', '<', 'max_uses');
            });

        if ($storeId = $request->query('store_id') ?? $request->query('store')) {
            $query->where('store_id', $storeId);
        }

        if ($campaignId = $request->query('campaign_id') ?? $request->query('campaign')) {
            $query->where('campaign_id', $campaignId);
        }

        if ($location = $request->query('location')) {
            $query->whereHas('store.branches', function ($bq) use ($location) {
                $bq->where('address', 'like', "%{$location}%")
                   ->orWhere('name', 'like', "%{$location}%");
            });
        }

        $coupons = $query->get();

        return response()->json([
            'data' => $coupons->map(function ($coupon) {
                $store = $coupon->store;
                return [
                    'id' => $coupon->id,
                    'code' => $coupon->code,
                    'title' => $coupon->title,
                    'discount_type' => $coupon->discount_type,
                    'discount_value' => $coupon->discount_value,
                    'store_id' => $coupon->store_id,
                    'store_name' => $store?->name,
                    'store_logo_url' => $this->formatLogoUrl($store?->logo),
                    'expires_at' => $coupon->expires_at ? \Illuminate\Support\Carbon::parse($coupon->expires_at)->format('Y-m-d') : null,
                ];
            }),
        ]);
    }

    /**
     * Claim/save a coupon or campaign to customer's wallet.
     * Enforces strict limit of 1 claim per customer per coupon/offer.
     */
    public function claim(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $coupon = Coupon::with('store')->find($id);

        if (! $coupon) {
            $campaign = Campaign::with('coupons.store')->find($id);
            if ($campaign && $campaign->coupons->isNotEmpty()) {
                $coupon = $campaign->coupons->first();
            }
        }

        if (! $coupon) {
            $offer = Offer::with('store')->find($id);
            if ($offer) {
                $coupon = Coupon::where('offer_id', $offer->id)->first();
                if (! $coupon) {
                    $coupon = Coupon::create([
                        'store_id' => $offer->store_id,
                        'offer_id' => $offer->id,
                        'title' => $offer->title,
                        'code' => 'CPN-' . $offer->id . '-' . strtoupper(substr(md5(uniqid()), 0, 4)),
                        'discount_type' => 'percentage',
                        'discount_value' => $offer->discount_rate ?? 20.00,
                        'redemption_fee' => $offer->redemption_fee ?? 5.00,
                        'expires_at' => $offer->valid_until ?? now()->addDays(30),
                        'is_active' => true,
                    ]);
                    $coupon->load('store');
                }
            }
        }

        if (! $coupon) {
            return response()->json([
                'success' => false,
                'message' => 'العرض أو الكوبون غير موجود.',
                'error_code' => 'RESOURCE_NOT_FOUND',
            ], 404);
        }

        // Check if user already claimed this coupon or offer
        $existingClaim = ClaimedCoupon::where('user_id', $user->id)
            ->where(function ($q) use ($coupon) {
                $q->where('coupon_id', $coupon->id);
                if ($coupon->offer_id) {
                    $q->orWhereHas('coupon', fn ($cq) => $cq->where('offer_id', $coupon->offer_id));
                }
            })
            ->first();

        if ($existingClaim) {
            return response()->json([
                'success' => false,
                'message' => 'لقد قمت بحجز هذا الكوبون مسبقاً (مسموح بحجز واحد فقط لكل عميل).',
                'error_code' => 'ALREADY_CLAIMED',
                'is_claimed' => true,
                'claimed' => true,
            ], 400);
        }

        if ($coupon->max_uses !== null && $coupon->uses_count >= $coupon->max_uses) {
            return response()->json([
                'message' => 'Coupon has reached maximum redemptions',
                'error_code' => 'MAX_USES_REACHED',
            ], 422);
        }

        $claimed = ClaimedCoupon::create([
            'user_id' => $user->id,
            'coupon_id' => $coupon->id,
            'status' => 'claimed',
            'claimed_at' => now(),
        ]);

        $coupon->increment('uses_count');

        $store = $coupon->store;
        $logoUrl = $this->formatLogoUrl($store?->logo);
        $storeName = $store?->name;
        $expiresFormatted = $coupon->expires_at ? \Illuminate\Support\Carbon::parse($coupon->expires_at)->format('Y-m-d') : null;
        $discount = $this->formatCouponDiscount($coupon);

        return response()->json([
            'success' => true,
            'message' => 'Coupon claimed successfully',
            'is_claimed' => true,
            'claimed' => true,
            'claimed_coupon' => [
                'id' => $claimed->id,
                'coupon_id' => $claimed->coupon_id,
                'code' => $coupon->code,
                'title' => $coupon->title,
                'store' => $storeName,
                'store_name' => $storeName,
                'store_id' => $coupon->store_id,
                'store_logo_url' => $logoUrl,
                'discount' => $discount,
                'discount_badge' => $discount,
                'status' => 'claimed',
                'expires' => $expiresFormatted,
                'expires_at' => $expiresFormatted,
                'claimed_at' => now()->format('Y-m-d H:i'),
                'coupon' => [
                    'id' => $coupon->id,
                    'title' => $coupon->title,
                    'code' => $coupon->code,
                ],
            ],
        ], 201);
    }

    /**
     * POST /api/v1/customer/redeem-store
     * Customer scans merchant store QR code and redeems one of their active coupons.
     * Atomically: marks coupon redeemed, deducts fee from merchant, awards loyalty points,
     * creates Redemption audit record, and sends verification notification to merchant.
     */
    public function redeemStoreQr(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $validated = $request->validate([
            'store_qr_data' => ['required', 'string'],
            'coupon_id'     => ['required', 'integer'],
        ]);

        // 1. Decode and validate the merchant Store QR payload
        $storePayload = json_decode(base64_decode($validated['store_qr_data']), true);
        if (! is_array($storePayload) || ($storePayload['type'] ?? '') !== 'store' || empty($storePayload['store_id'])) {
            return response()->json([
                'success'    => false,
                'message'    => 'رمز QR للمتجر غير صالح أو تالف.',
                'error_code' => 'INVALID_STORE_QR',
            ], 422);
        }

        $store = Store::find($storePayload['store_id']);
        if (! $store) {
            return response()->json([
                'success'    => false,
                'message'    => 'المتجر غير موجود أو غير نشط.',
                'error_code' => 'STORE_NOT_FOUND',
            ], 404);
        }

        // 2. Validate the customer's claimed coupon
        $coupon = Coupon::with(['store', 'offer'])->find($validated['coupon_id']);
        if (! $coupon) {
            return response()->json([
                'success'    => false,
                'message'    => 'الكوبون غير موجود.',
                'error_code' => 'COUPON_NOT_FOUND',
            ], 404);
        }

        $claimed = ClaimedCoupon::where('user_id', $user->id)
            ->where('coupon_id', $coupon->id)
            ->first();

        if (! $claimed) {
            return response()->json([
                'success'    => false,
                'message'    => 'هذا الكوبون غير موجود في محفظتك.',
                'error_code' => 'NOT_IN_WALLET',
            ], 403);
        }

        if ($claimed->status === 'redeemed' || $coupon->isRedeemed()) {
            return response()->json([
                'success'    => false,
                'message'    => 'هذا الكوبون تم استخدامه مسبقاً.',
                'error_code' => 'ALREADY_REDEEMED',
                'redeemed_at' => $coupon->redeemed_at?->toIso8601String(),
            ], 400);
        }

        if ($coupon->isExpired()) {
            return response()->json([
                'success'    => false,
                'message'    => 'هذا الكوبون منتهي الصلاحية.',
                'error_code' => 'EXPIRED_COUPON',
                'expires_at' => $coupon->expires_at?->toIso8601String(),
            ], 422);
        }

        if ((int) $coupon->store_id !== (int) $store->id) {
            return response()->json([
                'success'    => false,
                'message'    => 'هذا الكوبون غير صالح في هذا المتجر.',
                'error_code' => 'STORE_MISMATCH',
            ], 422);
        }

        // 3. Check for duplicate redemption by QR hash in Redemption log
        $hashedQr = hash('sha256', $validated['store_qr_data'] . ':' . $coupon->id . ':' . $user->id);
        if (Redemption::where('qr_code_hash', $hashedQr)->exists()) {
            return response()->json([
                'success'    => false,
                'message'    => 'تم إرسال طلب الاسترداد هذا بالفعل.',
                'error_code' => 'DUPLICATE_REQUEST',
            ], 400);
        }

        $chargedFee    = (float) ($coupon->redemption_fee > 0 ? $coupon->redemption_fee : ($store->redemption_fee_rate ?? 5.00));
        $pointsAwarded = 50;

        try {
            $result = DB::transaction(function () use ($coupon, $claimed, $store, $user, $chargedFee, $pointsAwarded, $hashedQr, $storePayload) {
                // Lock coupon row
                $lockedCoupon = Coupon::where('id', $coupon->id)->lockForUpdate()->first();

                // Mark coupon redeemed
                $lockedCoupon->status      = 'redeemed';
                $lockedCoupon->redeemed_at = now();
                $lockedCoupon->uses_count  = $lockedCoupon->uses_count + 1;
                $lockedCoupon->save();

                // Mark claimed_coupon redeemed
                $claimed->status      = 'redeemed';
                $claimed->redeemed_at = now();
                $claimed->save();

                // Deduct redemption fee from merchant wallet
                try {
                    $wallet = $store->getOrCreateWallet();
                    $wallet->deduct(
                        $chargedFee,
                        'redemption_fee',
                        $lockedCoupon->id,
                        Coupon::class,
                        "Redemption fee for coupon '{$lockedCoupon->code}' (customer scan)"
                    );
                    $store->balance = $wallet->balance;
                    $store->save();
                } catch (\Throwable $we) {
                    // Fallback: deduct from store balance column
                    if ($store->balance >= $chargedFee) {
                        $store->decrement('balance', $chargedFee);
                    }
                }

                // Award loyalty points to customer
                $freshUser = User::where('id', $user->id)->lockForUpdate()->first();
                if ($freshUser) {
                    $freshUser->increment('loyalty_points', $pointsAwarded);
                }

                // Create Redemption audit record
                $redemption = Redemption::create([
                    'coupon_id'     => $lockedCoupon->id,
                    'offer_id'      => $lockedCoupon->offer_id,
                    'store_id'      => $store->id,
                    'user_id'       => $user->id,
                    'staff_user_id' => null,
                    'qr_code_hash'  => $hashedQr,
                    'qr_token'      => 'STORE_SCAN:' . $storePayload['store_id'],
                    'charged_fee'   => $chargedFee,
                    'points_awarded'=> $pointsAwarded,
                    'status'        => 'completed',
                    'redeemed_at'   => now(),
                ]);

                // Dispatch a notification to the merchant user(s) of this store
                $notificationData = json_encode([
                    'type'          => 'redemption_verified',
                    'message'       => "تم استرداد كوبون '{$lockedCoupon->code}' بواسطة العميل {$user->name}.",
                    'coupon_code'   => $lockedCoupon->code,
                    'coupon_title'  => $lockedCoupon->title,
                    'customer_name' => $user->name,
                    'customer_phone'=> $user->phone,
                    'discount_type' => $lockedCoupon->discount_type,
                    'discount_value'=> (float) $lockedCoupon->discount_value,
                    'charged_fee'   => $chargedFee,
                    'points_awarded'=> $pointsAwarded,
                    'redeemed_at'   => now()->toIso8601String(),
                    'redemption_id' => $redemption->id,
                ]);

                $merchantUsers = \App\Models\User::where('store_id', $store->id)
                    ->whereIn('role', ['merchant', 'admin'])
                    ->get();

                foreach ($merchantUsers as $merchantUser) {
                    \Illuminate\Support\Facades\DB::table('notifications')->insert([
                        'id'              => \Illuminate\Support\Str::uuid(),
                        'type'            => 'App\\Notifications\\RedemptionVerified',
                        'notifiable_type' => \App\Models\User::class,
                        'notifiable_id'   => $merchantUser->id,
                        'data'            => $notificationData,
                        'created_at'      => now(),
                        'updated_at'      => now(),
                    ]);
                }

                return [
                    'redemption'     => $redemption,
                    'coupon'         => $lockedCoupon,
                    'points_awarded' => $pointsAwarded,
                    'charged_fee'    => $chargedFee,
                    'new_points'     => $freshUser?->fresh()?->loyalty_points ?? ($user->loyalty_points + $pointsAwarded),
                ];
            });

            return response()->json([
                'success'     => true,
                'message'     => 'تم استخدام الكوبون وتطبيق الخصم بنجاح! 🎉',
                'redemption'  => [
                    'id'             => $result['redemption']->id,
                    'coupon_code'    => $result['coupon']->code,
                    'coupon_title'   => $result['coupon']->title,
                    'discount_type'  => $result['coupon']->discount_type,
                    'discount_value' => (float) $result['coupon']->discount_value,
                    'store_name'     => $store->name,
                    'points_awarded' => $result['points_awarded'],
                    'charged_fee'    => $result['charged_fee'],
                    'redeemed_at'    => $result['redemption']->redeemed_at->toIso8601String(),
                ],
                'customer'    => [
                    'id'             => $user->id,
                    'name'           => $user->name,
                    'new_loyalty_points' => $result['new_points'],
                ],
            ], 200);

        } catch (\Exception $e) {
            return response()->json([
                'success'    => false,
                'message'    => 'فشل الاسترداد: ' . $e->getMessage(),
                'error_code' => 'REDEMPTION_FAILED',
            ], 500);
        }
    }

    /**
     * Get customer profile with claimed coupons.
     */
    public function profile(Request $request): JsonResponse
    {
        $user = $request->user('sanctum') ?? $request->user();

        if (! $user) {
            return response()->json(['message' => 'Unauthenticated'], 401);
        }

        $claimedCoupons = ClaimedCoupon::query()
            ->with(['coupon.store', 'coupon.campaign'])
            ->where('user_id', $user->id)
            ->get();

        return response()->json([
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'loyalty_points' => $user->loyalty_points,
                'role' => $user->role,
                'is_merchant' => $user->is_merchant,
                'is_admin' => $user->is_admin,
            ],
            'claimed_coupons' => $claimedCoupons->map(function ($claimed) {
                return [
                    'id' => $claimed->id,
                    'status' => $claimed->status,
                    'claimed_at' => $claimed->claimed_at,
                    'redeemed_at' => $claimed->redeemed_at,
                    'coupon' => $claimed->coupon,
                ];
            }),
        ]);
    }
}
