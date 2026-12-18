<?php

use App\Models\Campaign;
use App\Models\ClaimedCoupon;
use App\Models\Coupon;
use App\Models\FeeTransaction;
use App\Models\Offer;
use App\Models\Redemption;
use App\Models\Store;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

function offerPayload(array $overrides = []): array
{
    return array_replace([
        'title' => 'Coffee for two',
        'description' => 'Two coffees served together.',
        'terms' => 'Available at participating branches.',
        'category' => 'Cafes',
        'original_price' => 30,
        'discount_rate' => 20,
        'valid_until' => now()->addWeek()->toIso8601String(),
    ], $overrides);
}

test('merchant edits and cancellation appear in customer offers coupons campaigns and wallet', function () {
    Storage::fake('public');
    $store = Store::factory()->create(['balance' => 100, 'creation_fee_rate' => 10]);
    $merchant = User::factory()->merchant()->create(['store_id' => $store->id]);
    $otherMerchant = User::factory()->merchant()->create(['store_id' => Store::factory()->create()->id]);
    $customer = User::factory()->customer()->create();
    $campaign = Campaign::factory()->create();

    Sanctum::actingAs($merchant);
    $response = $this->post('/api/v1/merchant/offers/create', offerPayload([
        'campaign_id' => $campaign->id,
        'image' => UploadedFile::fake()->image('coffee.png'),
    ]), ['Accept' => 'application/json'])
        ->assertCreated()
        ->assertJsonPath('data.terms', 'Available at participating branches.')
        ->assertJsonPath('data.final_price', 24);
    $offerId = $response->json('data.id');
    $couponId = $response->json('data.coupon_id');
    $offer = Offer::findOrFail($offerId);
    Storage::disk('public')->assertExists($offer->banner_image);
    expect($response->json('data.banner_image'))->toContain('/storage/'.$offer->banner_image);

    Sanctum::actingAs($otherMerchant);
    $this->getJson('/api/v1/merchant/offers')->assertJsonCount(0, 'data');
    $this->postJson("/api/v1/merchant/offers/{$offerId}/update", ['title' => 'Another store'])->assertNotFound();
    $this->deleteJson("/api/v1/merchant/offers/{$offerId}")->assertNotFound();

    Sanctum::actingAs($customer);
    $this->postJson("/api/v1/customer/offers/{$offerId}/claim")
        ->assertCreated()
        ->assertJsonPath('claimed_coupon.coupon_id', $couponId);
    $this->getJson('/api/v1/customer/wallet')
        ->assertJsonPath('wallet.active.0.offer_id', $offerId)
        ->assertJsonPath('wallet.active.0.coupon_id', $couponId);

    Sanctum::actingAs($merchant);
    $this->postJson("/api/v1/merchant/offers/{$offerId}/update", [
        'title' => 'Coffee and cake',
        'discount_rate' => 10,
        'terms' => 'Available all week.',
    ])
        ->assertSuccessful()
        ->assertJsonPath('data.final_price', 27);
    $this->getJson('/api/v1/offers')
        ->assertJsonPath('data.0.title', 'Coffee and cake')
        ->assertJsonPath('data.0.terms', 'Available all week.');
    $this->getJson('/api/v1/customer/coupons')
        ->assertJsonPath('data.0.title', 'Coffee and cake');

    $this->postJson("/api/v1/merchant/offers/{$offerId}/update", ['is_active' => false])->assertSuccessful();
    $this->getJson('/api/v1/merchant/offers')->assertJsonPath('data.0.status', 'paused');
    $this->getJson("/api/v1/offers/{$offerId}")->assertNotFound();
    $this->getJson('/api/v1/customer/coupons')->assertJsonCount(0, 'data');
    $this->getJson('/api/v1/customer/campaigns')->assertJsonCount(0, 'data');
    $this->deleteJson("/api/v1/merchant/offers/{$offerId}")->assertSuccessful();

    Sanctum::actingAs($customer);
    $this->getJson('/api/v1/offers?include_inactive=1')->assertJsonCount(0, 'data');
    $this->getJson('/api/v1/customer/wallet')
        ->assertJsonCount(0, 'wallet.active')
        ->assertJsonPath('wallet.expired.0.coupon_id', $couponId);
    $this->postJson("/api/v1/customer/offers/{$offerId}/claim")->assertNotFound();
});

test('publishing uses the store fee and requires a funded wallet', function () {
    $store = Store::factory()->create(['balance' => 0, 'creation_fee_rate' => 5]);
    $merchant = User::factory()->merchant()->create(['store_id' => $store->id]);
    Sanctum::actingAs($merchant);

    $this->getJson('/api/v1/merchant/dashboard')->assertJsonPath('can_publish_offer', false);
    $this->postJson('/api/v1/merchant/offers/create', offerPayload(['creation_fee' => 0]))
        ->assertStatus(402)
        ->assertJsonPath('required_amount', 5)
        ->assertJsonPath('error_code', 'INSUFFICIENT_FEE_BALANCE');
    expect(Offer::count())->toBe(0);
    expect(FeeTransaction::count())->toBe(0);

    $store->getOrCreateWallet()->deposit(5);
    $this->getJson('/api/v1/merchant/dashboard')->assertJsonPath('can_publish_offer', true);
    $this->postJson('/api/v1/merchant/offers/create', offerPayload(['creation_fee' => 0]))
        ->assertCreated()
        ->assertJsonPath('data.creation_fee', 5);
    expect((float) $store->wallet()->firstOrFail()->balance)->toBe(0.0);
    expect(FeeTransaction::where('type', 'offer_creation_fee')->count())->toBe(1);
});

test('offer claim resolves the linked coupon, retries safely, and supports two customers redeeming separately', function () {
    $store = Store::factory()->create(['balance' => 100]);
    $merchant = User::factory()->merchant()->create(['store_id' => $store->id]);
    $customer = User::factory()->customer()->create();
    $secondCustomer = User::factory()->customer()->create();
    $otherMerchant = User::factory()->merchant()->create(['store_id' => Store::factory()->create()->id]);
    $unrelatedCoupon = Coupon::factory()->create(['store_id' => $store->id]);

    Sanctum::actingAs($merchant);
    $offer = $this->postJson('/api/v1/merchant/offers/create', offerPayload())->assertCreated()->json('data');
    $offerId = $offer['id'];
    $couponId = $offer['coupon_id'];
    expect($offerId)->toBe($unrelatedCoupon->id)
        ->and($couponId)->not->toBe($unrelatedCoupon->id);

    Sanctum::actingAs($customer);
    $this->postJson("/api/v1/customer/offers/{$offerId}/claim")
        ->assertCreated()
        ->assertJsonPath('claimed_coupon.coupon_id', $couponId);
    $this->postJson("/api/v1/customer/offers/{$offerId}/claim")
        ->assertOk()
        ->assertJsonPath('claimed_coupon.coupon_id', $couponId);
    $qrToken = $this->postJson('/api/v1/qr/generate', ['coupon_id' => $couponId])->assertOk()->json('qr_token');
    expect(ClaimedCoupon::count())->toBe(1);
    expect(Coupon::findOrFail($couponId)->uses_count)->toBe(0);

    Sanctum::actingAs($secondCustomer);
    $this->postJson("/api/v1/customer/offers/{$offerId}/claim")->assertCreated();

    Sanctum::actingAs($otherMerchant);
    $this->postJson('/api/v1/merchant/verify-qr', ['qr_token' => $qrToken])->assertNotFound();

    Sanctum::actingAs($merchant);
    $storeQr = $this->getJson('/api/v1/merchant/store-qr')->assertOk()->json('qr_data');
    $this->postJson('/api/v1/merchant/verify-qr', ['qr_token' => $qrToken])
        ->assertOk()
        ->assertJsonPath('data.customer_user.id', $customer->id);
    $this->postJson('/api/v1/merchant/verify-qr', ['qr_token' => $qrToken])
        ->assertStatus(400)
        ->assertJsonPath('error_code', 'ALREADY_REDEEMED');

    Sanctum::actingAs($secondCustomer);
    $this->getJson('/api/v1/customer/wallet')->assertJsonPath('wallet.active.0.coupon_id', $couponId);
    $this->postJson('/api/v1/customer/redeem-store', ['store_qr_data' => $storeQr, 'coupon_id' => $couponId])
        ->assertOk();

    expect(Redemption::where('coupon_id', $couponId)->count())->toBe(2);
    expect(Coupon::findOrFail($couponId)->uses_count)->toBe(2);
});
