<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Qr\VerifyQrRequest;
use App\Http\Resources\Api\V1\RedemptionResource;
use App\Models\ClaimedCoupon;
use App\Models\Coupon;
use App\Models\Redemption;
use App\Models\Store;
use App\Models\User;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;

class QrVerificationController extends Controller
{
    /**
     * POST /api/v1/merchant/verify-qr
     * Atomically verifies QR token, checks single-use status, marks redemption, updates customer claimed status to 'redeemed', and deducts Redemption Fee from merchant wallet.
     */
    public function verifyQr(VerifyQrRequest $request): JsonResponse
    {
        $staffUser = $request->user();

        if (! $staffUser) {
            return response()->json([
                'success' => false,
                'message' => 'Authentication required.',
                'error_code' => 'UNAUTHENTICATED',
            ], 401);
        }

        $store = $staffUser->store ?? Store::find($staffUser->store_id);

        if (! $store || ! $store->is_active) {
            return response()->json([
                'success' => false,
                'message' => 'No store found for this merchant account.',
                'error_code' => 'STORE_NOT_FOUND',
            ], 404);
        }

        $branchId = $request->integer('branch_id') ?: null;
        if ($branchId !== null && ! $store->branches()->where('is_active', true)->whereKey($branchId)->exists()) {
            return $this->failure('الفرع غير متاح لهذا المتجر.', 'BRANCH_NOT_FOUND', 422);
        }

        $qrTokenInput = trim($request->qr_token ?? $request->coupon_code ?? $request->qr_code_hash ?? '');

        if (empty($qrTokenInput)) {
            return response()->json([
                'success' => false,
                'message' => 'QR token or coupon code is required.',
                'error_code' => 'INVALID_INPUT',
            ], 422);
        }

        $payload = $this->readPass($qrTokenInput);
        if ($payload instanceof JsonResponse) {
            return $payload;
        }

        $couponQuery = Coupon::query()->where('store_id', $store->id);
        if ($payload) {
            $couponQuery->whereKey($payload['coupon_id']);
        } else {
            $couponQuery->where(fn ($query) => $query->where('code', $qrTokenInput)->orWhere('qr_token', $qrTokenInput));
        }

        $coupon = $couponQuery->first();
        if (! $coupon) {
            return $this->failure('الكوبون غير موجود في هذا المتجر.', 'COUPON_NOT_FOUND', 404);
        }

        // A static code can identify a customer only when the coupon has an owner.
        $targetUserId = $payload['user_id'] ?? $coupon->user_id;
        if (! $targetUserId) {
            return $this->failure('يرجى مسح رمز الكوبون من محفظة العميل.', 'CUSTOMER_NOT_FOUND', 422);
        }

        if ($coupon->user_id !== null && $coupon->user_id !== (int) $targetUserId) {
            return $this->failure('الكوبون غير متاح لهذا العميل.', 'COUPON_NOT_AVAILABLE', 422);
        }

        // 3. Validate Single-Use / Already Redeemed status -> HTTP 400 Bad Request
        if ($coupon->isRedeemed()) {
            return response()->json([
                'success' => false,
                'message' => 'هذا الكوبون تم استخدامه واستبداله سابقاً.',
                'error_code' => 'ALREADY_REDEEMED',
                'redeemed_at' => $coupon->redeemed_at?->toIso8601String(),
            ], 400);
        }

        // 4. Validate Expiration -> HTTP 422 Unprocessable Entity
        if ($coupon->isExpired() || ! $coupon->is_active) {
            return response()->json([
                'success' => false,
                'message' => 'هذا الكوبون منتهي الصلاحية.',
                'error_code' => 'EXPIRED_COUPON',
                'expires_at' => $coupon->expires_at?->toIso8601String(),
            ], 422);
        }

        $redemptionFee = (float) ($coupon->redemption_fee > 0 ? $coupon->redemption_fee : ($store->redemption_fee_rate ?? 5.00));

        $redemption = DB::transaction(function () use ($coupon, $store, $staffUser, $targetUserId, $redemptionFee, $qrTokenInput, $payload, $branchId) {
            $store = Store::query()->lockForUpdate()->findOrFail($store->id);
            $coupon = Coupon::available()->withRemainingUses()->lockForUpdate()->find($coupon->id);

            if (! $coupon) {
                return null;
            }

            $claim = ClaimedCoupon::query()
                ->where('user_id', $targetUserId)
                ->where('coupon_id', $coupon->id)
                ->lockForUpdate()
                ->first();

            if ($claim && $claim->status !== 'claimed') {
                return $this->failure('هذا الكوبون تم استخدامه سابقاً.', 'ALREADY_REDEEMED', 400);
            }

            if (($payload !== null || $coupon->isSharedOfferCoupon()) && ! $claim) {
                return $this->failure('الكوبون غير موجود في محفظة هذا العميل.', 'NOT_IN_WALLET', 422);
            }

            if (isset($payload['claimed_id']) && $claim?->id !== (int) $payload['claimed_id']) {
                return $this->failure('رمز الكوبون غير صالح.', 'INVALID_QR_TOKEN', 422);
            }

            $wallet = $store->getOrCreateWallet();
            $wallet = $store->wallet()->lockForUpdate()->findOrFail($wallet->id);
            if ($wallet->status !== 'active' || (float) $wallet->balance < $redemptionFee) {
                return response()->json([
                    'success' => false,
                    'message' => 'رصيد محفظة التاجر غير كافٍ لخصم رسوم التحقق.',
                    'error_code' => 'INSUFFICIENT_FEE_BALANCE',
                    'required_amount' => $redemptionFee,
                    'current_balance' => (float) $wallet->balance,
                ], 402);
            }

            if ($redemptionFee > 0) {
                $wallet->deduct(
                    $redemptionFee,
                    'redemption_fee',
                    $coupon->id,
                    Coupon::class,
                    "Redemption fee for coupon '{$coupon->code}'"
                );
            }

            // Update store balance column for sync
            $store->balance = $wallet->balance;
            $store->save();

            $coupon->recordRedemption();

            $claim?->update([
                'status' => 'redeemed',
                'redeemed_at' => now(),
            ]);

            // Award loyalty points to customer
            User::query()->where('id', $targetUserId)->increment('loyalty_points', 50);

            // Record redemption log
            return Redemption::create([
                'coupon_id' => $coupon->id,
                'offer_id' => $coupon->offer_id,
                'store_id' => $store->id,
                'branch_id' => $branchId,
                'user_id' => $targetUserId,
                'staff_user_id' => $staffUser->id,
                'qr_code_hash' => hash('sha256', $qrTokenInput),
                'qr_token' => $qrTokenInput,
                'charged_fee' => $redemptionFee,
                'points_awarded' => 50,
                'status' => 'completed',
                'redeemed_at' => now(),
            ]);
        }, 3);

        if ($redemption instanceof JsonResponse) {
            return $redemption;
        }

        if ($redemption === null) {
            return $this->failure('هذا الكوبون غير متاح للاسترداد.', 'COUPON_NOT_AVAILABLE', 422);
        }

        return response()->json([
            'success' => true,
            'message' => 'تم التحقق من الكوبون واسترداده بنجاح.',
            'data' => new RedemptionResource($redemption->load(['coupon', 'store', 'user', 'staffUser'])),
        ]);
    }

    /** @return array<string, mixed>|JsonResponse|null */
    private function readPass(string $input): array|JsonResponse|null
    {
        $raw = base64_decode($input, true);
        $decoded = ($raw !== false ? json_decode($raw, true) : null) ?? json_decode($input, true);
        $secret = config('app.key');

        if (is_array($decoded) && isset($decoded['payload'])) {
            $payload = $decoded['payload'];
            $signature = $decoded['hmac'] ?? null;
            $encoded = is_array($payload) ? json_encode($payload) : false;
            if ($encoded === false || ! is_string($signature) || ! is_string($secret)
                || ! hash_equals(hash_hmac('sha256', $encoded, $secret), $signature)) {
                return $this->failure('رمز الكوبون غير صالح.', 'SECURITY_HASH_MISMATCH', 422);
            }
        } elseif (is_array($decoded) && isset($decoded['coupon_id'])) {
            $couponId = (int) $decoded['coupon_id'];
            $userId = (int) ($decoded['user_id'] ?? 0);
            $timestamp = (int) ($decoded['timestamp'] ?? 0);
            $nonce = $decoded['nonce'] ?? null;
            $signature = $decoded['signature'] ?? null;
            if (! is_string($signature) || ! is_string($nonce) || ! is_string($secret)
                || ! hash_equals(hash_hmac('sha256', "coupon:{$couponId}|user:{$userId}|time:{$timestamp}|nonce:{$nonce}", $secret), $signature)) {
                return $this->failure('رمز الكوبون غير صالح.', 'SECURITY_HASH_MISMATCH', 422);
            }

            $payload = ['coupon_id' => $couponId, 'user_id' => $userId, 'expires_at' => $timestamp + 30];
        } else {
            try {
                $payload = json_decode(Crypt::decrypt($input), true);
            } catch (DecryptException) {
                return null;
            }
        }

        if (! is_array($payload) || empty($payload['coupon_id']) || empty($payload['user_id'])) {
            return $this->failure('رمز الكوبون غير صالح.', 'INVALID_QR_TOKEN', 422);
        }

        if ((int) ($payload['expires_at'] ?? 0) <= now()->timestamp) {
            return $this->failure('انتهت صلاحية رمز QR. يرجى تحديث الرمز.', 'EXPIRED_QR_TOKEN', 422);
        }

        return $payload;
    }

    private function failure(string $message, string $code, int $status): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message, 'error_code' => $code], $status);
    }
}
