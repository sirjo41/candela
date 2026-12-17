<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Offer;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class SavedOfferController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $ids = Offer::query()
            ->discoverable()
            ->join('saved_offers', 'saved_offers.offer_id', '=', 'offers.id')
            ->where('saved_offers.user_id', $request->user()->getAuthIdentifier())
            ->pluck('offers.id');

        return response()->json(['offer_ids' => $ids]);
    }

    public function store(Request $request, int $id): Response
    {
        DB::transaction(function () use ($request, $id): void {
            Offer::query()->discoverable()->lockForUpdate()->findOrFail($id);

            DB::table('saved_offers')->insertOrIgnore([
                'user_id' => $request->user()->getAuthIdentifier(),
                'offer_id' => $id,
            ]);
        }, 3);

        return response()->noContent();
    }

    public function destroy(Request $request, int $id): Response
    {
        DB::table('saved_offers')
            ->where('user_id', $request->user()->getAuthIdentifier())
            ->where('offer_id', $id)
            ->delete();

        return response()->noContent();
    }
}
