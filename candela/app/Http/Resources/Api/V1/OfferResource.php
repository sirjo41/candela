<?php

namespace App\Http\Resources\Api\V1;

use App\Models\ClaimedCoupon;
use App\Models\Coupon;
use App\Models\Offer;
use App\Models\Redemption;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Offer */
class OfferResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $remainingSeconds = $this->valid_until ? max(0, now()->diffInSeconds($this->valid_until, false)) : 0;

        $user = $request->user('sanctum') ?? $request->user();
        $claims = ClaimedCoupon::whereHas('coupon', fn ($coupon) => $coupon->where('offer_id', $this->id));
        $isClaimed = $user && (clone $claims)->where('user_id', $user->id)->exists();
        $redemptions = Redemption::where('offer_id', $this->id)
            ->orWhereHas('coupon', fn ($coupon) => $coupon->where('offer_id', $this->id))
            ->count();
        $usedCoupons = (clone $claims)->whereIn('status', ['redeemed', 'used'])->count();
        $redeemedCouponCount = Coupon::where('offer_id', $this->id)->whereIn('status', ['redeemed', 'used'])->count();
        $redemptionsCount = max($redemptions, $usedCoupons, $redeemedCouponCount);
        $claimedCount = max($claims->count(), $redemptionsCount);

        $finalPrice = $this->final_price !== null ? (float) $this->final_price : null;

        return [
            'id' => $this->id,
            'coupon_id' => $this->primaryCoupon?->id,
            'campaign_id' => $this->primaryCoupon?->campaign_id,
            'store_id' => $this->store_id,
            'store_name' => $this->store?->name,
            'store_logo_url' => $this->publicAssetUrl($this->store?->logo),
            'store_phone' => $this->store?->phone,
            'store_address' => $this->store?->address,
            'title' => $this->title,
            'description' => $this->description,
            'terms' => $this->terms,
            'category' => $this->category,
            'original_price' => (float) $this->original_price,
            'original_price_formatted' => number_format((float) $this->original_price, 2).' D.L',
            'discount_rate' => (float) $this->discount_rate,
            'discount_type' => $this->primaryCoupon?->discount_type,
            'discount_value' => $this->primaryCoupon ? (float) $this->primaryCoupon->discount_value : null,
            'final_price' => $finalPrice,
            'discounted_price' => $finalPrice,
            'final_price_formatted' => $finalPrice !== null ? number_format($finalPrice, 2).' D.L' : null,
            'currency' => 'D.L',
            'discount_badge' => $this->discount_badge,
            'creation_fee' => (float) $this->creation_fee,
            'redemption_fee' => (float) $this->redemption_fee,
            'banner_image' => $this->publicAssetUrl($this->banner_image),
            'branch_location' => $this->branch_location ?? $this->store?->address,
            'latitude' => $this->latitude ? (float) $this->latitude : null,
            'longitude' => $this->longitude ? (float) $this->longitude : null,
            'distance_km' => isset($this->distance_km) ? round((float) $this->distance_km, 2) : null,
            'valid_until' => $this->valid_until?->toIso8601String(),
            'remaining_seconds' => $remainingSeconds,
            'is_active' => (bool) $this->is_active,
            'status' => $remainingSeconds <= 0 ? 'expired' : ($this->is_active ? 'active' : 'paused'),
            'claimed' => $isClaimed,
            'is_claimed' => $isClaimed,
            'claimed_count' => $claimedCount,
            'claims' => $claimedCount,
            'redemptions_count' => $redemptionsCount,
            'redemptions' => $redemptionsCount,
            'uses_count' => $redemptionsCount,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }

    private function publicAssetUrl(?string $path): ?string
    {
        if (! $path || str_starts_with($path, 'https://') || str_starts_with($path, 'http://')) {
            return $path;
        }

        return asset('storage/'.ltrim($path, '/'));
    }
}
