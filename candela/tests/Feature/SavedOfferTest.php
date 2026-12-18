<?php

use App\Models\Offer;
use App\Models\Store;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

test('saved offers are private, idempotent and only display discoverable deals', function () {
    $customer = User::factory()->customer()->create();
    $otherCustomer = User::factory()->customer()->create();
    $store = Store::factory()->create(['is_active' => true]);
    $offer = Offer::query()->create([
        'store_id' => $store->id,
        'title' => 'Local lunch',
        'valid_until' => now()->addWeek(),
        'is_active' => true,
    ]);
    $url = '/api/v1/customer/saved-offers';
    $savedOfferUrl = "{$url}/{$offer->id}";

    $this->getJson($url)->assertUnauthorized();
    $this->getJson("/api/v1/offers/{$offer->id}")
        ->assertOk()
        ->assertJsonPath('data.final_price', null);
    Sanctum::actingAs($customer);
    $this->putJson($savedOfferUrl)->assertNoContent();
    $this->putJson($savedOfferUrl)->assertNoContent();
    $this->getJson($url)->assertExactJson(['offer_ids' => [$offer->id]]);

    Sanctum::actingAs($otherCustomer);
    $this->deleteJson($savedOfferUrl)->assertNoContent();
    $this->getJson($url)->assertExactJson(['offer_ids' => []]);

    Sanctum::actingAs($customer);
    $this->getJson($url)->assertExactJson(['offer_ids' => [$offer->id]]);
    $offer->update(['is_active' => false]);
    $this->getJson($url)->assertExactJson(['offer_ids' => []]);
    $this->putJson($savedOfferUrl)->assertNotFound();

    $this->deleteJson($savedOfferUrl)->assertNoContent();
    $offer->update(['is_active' => true]);
    $this->getJson($url)->assertExactJson(['offer_ids' => []]);
});
