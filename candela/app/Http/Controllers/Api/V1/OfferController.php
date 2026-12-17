<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Offer\CreateOfferRequest;
use App\Http\Requests\Api\V1\Offer\FilterOfferRequest;
use App\Http\Resources\Api\V1\OfferResource;
use App\Models\Offer;
use App\Models\Store;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Throwable;

class OfferController extends Controller
{
    public function index(FilterOfferRequest $request): JsonResponse
    {
        $user = $request->user('sanctum') ?? $request->user();

        // Older clients request the merchant's offers through this flag.
        if ($request->boolean('include_inactive') && $user?->isMerchant()) {
            return $this->merchantOffers($request);
        }

        $minDiscount = $request->query('min_discount') ?? $request->query('discount_percentage');
        $latitude = $request->query('latitude');
        $longitude = $request->query('longitude');

        $offers = Offer::query()
            ->with(['store', 'primaryCoupon'])
            ->discoverable()
            ->byCategory($request->query('category'))
            ->minDiscount($minDiscount !== null ? (float) $minDiscount : null)
            ->withinDistance(
                $latitude !== null ? (float) $latitude : null,
                $longitude !== null ? (float) $longitude : null,
                (float) $request->query('radius', 10),
            )
            ->latest()
            ->get();

        return response()->json([
            'success' => true,
            'count' => $offers->count(),
            'data' => OfferResource::collection($offers),
        ]);
    }

    public function merchantOffers(Request $request): JsonResponse
    {
        $user = $request->user('sanctum') ?? $request->user();
        $offers = Offer::query()
            ->with(['store', 'primaryCoupon'])
            ->where('store_id', $user?->store_id)
            ->latest()
            ->get();

        return response()->json([
            'success' => true,
            'count' => $offers->count(),
            'data' => OfferResource::collection($offers),
        ]);
    }

    public function show(int $id): JsonResponse
    {
        $offer = Offer::with(['store', 'primaryCoupon'])->discoverable()->findOrFail($id);

        return response()->json(['success' => true, 'data' => new OfferResource($offer)]);
    }

    public function create(CreateOfferRequest $request): JsonResponse
    {
        $data = $request->validated();
        $uploadPath = null;

        try {
            $result = DB::transaction(function () use ($request, $data, &$uploadPath) {
                $store = Store::query()->where('is_active', true)->lockForUpdate()->findOrFail($request->user()->store_id);
                $wallet = $store->getOrCreateWallet();
                $wallet = $store->wallet()->lockForUpdate()->findOrFail($wallet->id);
                $creationFee = $store->offerCreationFee();
                $redemptionFee = (float) ($store->redemption_fee_rate ?? 5);

                if (! $store->canPublishOffer($wallet)) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Merchant wallet cannot cover the offer creation fee.',
                        'error_code' => 'INSUFFICIENT_FEE_BALANCE',
                        'required_amount' => $creationFee,
                        'current_balance' => (float) $wallet->balance,
                    ], 402);
                }

                $uploadPath = $request->file('image')?->store('offers', 'public');
                if ($request->hasFile('image') && ! $uploadPath) {
                    abort(500, 'Unable to store the offer image.');
                }

                $offer = $store->offers()->create(array_merge(
                    Arr::only($data, ['title', 'description', 'terms', 'category', 'original_price', 'discount_rate', 'valid_until']),
                    [
                        'final_price' => $this->finalPrice($data['original_price'] ?? null, $data['discount_rate'] ?? null),
                        'creation_fee' => $creationFee,
                        'redemption_fee' => $redemptionFee,
                        'discount_badge' => $data['discount_badge'] ?? $this->discountBadge($data['discount_rate'] ?? null),
                        'banner_image' => $uploadPath ?? ($data['banner_image'] ?? null),
                        'branch_location' => $data['branch_location'] ?? $store->address,
                        'latitude' => $data['latitude'] ?? $store->latitude,
                        'longitude' => $data['longitude'] ?? $store->longitude,
                        'is_active' => true,
                    ],
                ));

                $offer->coupons()->create([
                    'store_id' => $store->id,
                    'campaign_id' => $data['campaign_id'] ?? null,
                    'title' => $offer->title,
                    'code' => 'CPN-'.$offer->id.'-'.Str::upper(Str::random(8)),
                    'discount_type' => $this->discountType($data['discount_type'] ?? 'percentage'),
                    'discount_value' => $data['discount_value'] ?? $offer->discount_rate ?? 0,
                    'redemption_fee' => $redemptionFee,
                    'expires_at' => $offer->valid_until,
                    'is_active' => true,
                ]);

                if ($creationFee > 0) {
                    $wallet->deduct($creationFee, 'offer_creation_fee', $offer->id, Offer::class, "Offer creation fee for '{$offer->title}'");
                }

                $store->update(['balance' => $wallet->balance]);

                return $offer;
            });
        } catch (Throwable $exception) {
            if ($uploadPath) {
                Storage::disk('public')->delete($uploadPath);
            }

            throw $exception;
        }

        if ($result instanceof JsonResponse) {
            return $result;
        }

        return response()->json([
            'success' => true,
            'message' => 'Offer created successfully.',
            'data' => new OfferResource($result->load(['store', 'primaryCoupon'])),
        ], 201);
    }

    public function update(CreateOfferRequest $request, int $id): JsonResponse
    {
        $data = $request->validated();
        $uploadPath = null;
        $previousBanner = null;

        try {
            $offer = DB::transaction(function () use ($request, $id, $data, &$uploadPath, &$previousBanner) {
                $offer = Offer::query()
                    ->where('store_id', $request->user()->store_id)
                    ->lockForUpdate()
                    ->findOrFail($id);

                $uploadPath = $request->file('image')?->store('offers', 'public');
                if ($request->hasFile('image') && ! $uploadPath) {
                    abort(500, 'Unable to store the offer image.');
                }

                $previousBanner = $offer->banner_image;
                $offer->fill(Arr::only($data, [
                    'title', 'description', 'terms', 'category', 'discount_badge', 'banner_image', 'branch_location',
                    'latitude', 'longitude', 'original_price', 'discount_rate', 'valid_until', 'is_active',
                ]));

                if ($uploadPath) {
                    $offer->banner_image = $uploadPath;
                }

                if (array_key_exists('original_price', $data) || array_key_exists('discount_rate', $data)) {
                    $offer->final_price = $this->finalPrice($offer->original_price, $offer->discount_rate);
                }

                if (! array_key_exists('discount_badge', $data) && array_key_exists('discount_rate', $data)) {
                    $offer->discount_badge = $this->discountBadge($offer->discount_rate);
                }

                $offer->save();

                $changes = [
                    'title' => $offer->title,
                    'expires_at' => $offer->valid_until,
                    'is_active' => $offer->is_active,
                ];

                if (isset($data['discount_type'])) {
                    $changes['discount_type'] = $this->discountType($data['discount_type']);
                }

                if (isset($data['discount_value'])) {
                    $changes['discount_value'] = $data['discount_value'];
                } elseif (isset($data['discount_rate'])) {
                    $offer->coupons()->where('discount_type', 'percentage')->update(['discount_value' => $data['discount_rate']]);
                }

                $offer->coupons()->update($changes);

                return $offer;
            });
        } catch (Throwable $exception) {
            if ($uploadPath) {
                Storage::disk('public')->delete($uploadPath);
            }

            throw $exception;
        }

        if ($previousBanner !== $offer->banner_image && preg_match('#^offers/[a-zA-Z0-9]+\.(jpe?g|png|webp)$#i', $previousBanner ?? '')) {
            Storage::disk('public')->delete($previousBanner);
        }

        return response()->json([
            'success' => true,
            'message' => 'Offer updated successfully.',
            'data' => new OfferResource($offer->load(['store', 'primaryCoupon'])),
        ]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        DB::transaction(function () use ($request, $id) {
            $offer = Offer::withTrashed()
                ->where('store_id', $request->user()->store_id)
                ->lockForUpdate()
                ->findOrFail($id);

            if (! $offer->trashed()) {
                $offer->coupons()->update(['is_active' => false]);
                $offer->delete();
            }
        });

        return response()->json(['success' => true, 'message' => 'Offer deleted successfully.']);
    }

    private function finalPrice(int|float|string|null $originalPrice, int|float|string|null $discountRate): ?float
    {
        return $originalPrice !== null && $discountRate !== null
            ? Offer::calculateFinalPrice((float) $originalPrice, (float) $discountRate)
            : null;
    }

    private function discountBadge(int|float|string|null $discountRate): string
    {
        return $discountRate === null ? 'عرض خاص' : '-'.(float) $discountRate.'%';
    }

    private function discountType(string $type): string
    {
        return in_array($type, ['fixed', 'fixed_amount'], true) ? 'fixed_amount' : 'percentage';
    }
}
