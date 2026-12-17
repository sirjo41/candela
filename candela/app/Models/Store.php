<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Facades\DB;

class Store extends Model
{
    use HasFactory, SoftDeletes;

    protected $fillable = [
        'name',
        'business_registration',
        'logo',
        'phone',
        'address',
        'latitude',
        'longitude',
        'is_active',
        'creation_fee_rate',
        'redemption_fee_rate',
        'balance',
    ];

    protected $casts = [
        'is_active' => 'boolean',
        'creation_fee_rate' => 'decimal:2',
        'redemption_fee_rate' => 'decimal:2',
        'balance' => 'decimal:2',
        'latitude' => 'float',
        'longitude' => 'float',
    ];

    public function merchants(): HasMany
    {
        return $this->hasMany(User::class);
    }

    public function owners(): HasMany
    {
        return $this->merchants();
    }

    /** @return HasMany<Branch, $this> */
    public function branches(): HasMany
    {
        return $this->hasMany(Branch::class);
    }

    public function offers(): HasMany
    {
        return $this->hasMany(Offer::class);
    }

    public function coupons(): HasMany
    {
        return $this->hasMany(Coupon::class);
    }

    public function redemptions(): HasMany
    {
        return $this->hasMany(Redemption::class);
    }

    /** @return HasOne<Wallet, $this> */
    public function wallet(): HasOne
    {
        return $this->hasOne(Wallet::class, 'store_id');
    }

    public function feeTransactions(): HasMany
    {
        return $this->hasMany(FeeTransaction::class, 'store_id');
    }

    /**
     * Get or create platform wallet for merchant.
     */
    public function getOrCreateWallet(): Wallet
    {
        $wallet = $this->wallet()->first();
        if ($wallet) {
            return $wallet;
        }

        return DB::transaction(function (): Wallet {
            $store = self::query()->lockForUpdate()->findOrFail($this->getKey());

            return $store->wallet()->firstOrCreate([], [
                'balance' => $store->balance ?? 0,
                'currency' => 'D.L',
                'status' => 'active',
            ]);
        }, 3);
    }

    public function offerCreationFee(): float
    {
        return (float) ($this->creation_fee_rate ?? 50);
    }

    public function canPublishOffer(Wallet $wallet): bool
    {
        return $this->is_active && $wallet->status === 'active'
            && (float) $wallet->balance > 0 && (float) $wallet->balance >= $this->offerCreationFee();
    }

    public function getTotalCreationFeesAttribute(): float
    {
        return (float) $this->coupons()->sum('creation_fee');
    }

    public function getTotalRedemptionFeesAttribute(): float
    {
        $storeId = $this->id;

        return (float) Redemption::query()
            ->where(function ($q) use ($storeId) {
                $q->where('store_id', $storeId)
                    ->orWhereHas('branch', fn ($bq) => $bq->where('store_id', $storeId))
                    ->orWhereHas('coupon', fn ($cq) => $cq->where('store_id', $storeId));
            })
            ->sum('charged_fee');
    }

    public function getGrandTotalFeesAttribute(): float
    {
        return $this->total_creation_fees + $this->total_redemption_fees;
    }
}
