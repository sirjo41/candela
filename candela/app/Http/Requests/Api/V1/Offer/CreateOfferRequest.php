<?php

namespace App\Http\Requests\Api\V1\Offer;

use Illuminate\Foundation\Http\FormRequest;

class CreateOfferRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $presence = $this->route('id') === null ? ['required'] : ['sometimes', 'required'];

        return [
            'title' => [...$presence, 'string', 'max:255'],
            'campaign_id' => ['nullable', 'integer', 'exists:campaigns,id'],
            'description' => ['nullable', 'string'],
            'terms' => ['nullable', 'string', 'max:5000'],
            'category' => [...$presence, 'string', 'max:100'],
            'original_price' => ['nullable', 'numeric', 'between:0,99999999.99'],
            'discount_rate' => ['nullable', 'numeric', 'between:0,100'],
            'discount_type' => ['nullable', 'in:percentage,fixed,fixed_amount'],
            'discount_value' => ['nullable', 'numeric', 'between:0,999999.99'],
            'discount_badge' => ['nullable', 'string', 'max:50'],
            'banner_image' => ['nullable', 'url:http,https', 'max:255'],
            'image' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
            'branch_location' => ['nullable', 'string', 'max:255'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'valid_until' => [...$presence, 'date', 'after:now'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }
}
