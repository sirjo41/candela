<?php

namespace App\Filament\Resources\StoreResource\Pages;

use App\Filament\Resources\StoreResource;
use App\Models\Store;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Actions\ForceDeleteAction;
use Filament\Actions\RestoreAction;
use Filament\Actions\ViewAction;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;
use Illuminate\Support\Facades\DB;

class EditStore extends EditRecord
{
    protected static string $resource = StoreResource::class;

    protected function getHeaderActions(): array
    {
        return [
            ViewAction::make(),
            Action::make('creditWallet')
                ->label('Credit merchant wallet / شحن محفظة التاجر')
                ->authorize('update')
                ->visible(fn (Store $record): bool => ! $record->trashed())
                ->schema([
                    TextInput::make('amount')
                        ->label('Amount / المبلغ')
                        ->prefix('D.L')
                        ->numeric()
                        ->minValue(0.01)
                        ->maxValue(99999999.99)
                        ->step(0.01)
                        ->rules(['decimal:0,2'])
                        ->required(),
                ])
                ->action(function (array $data, Store $record): void {
                    DB::transaction(function () use ($data, $record): void {
                        $store = Store::query()->lockForUpdate()->findOrFail($record->id);
                        $wallet = $store->getOrCreateWallet();
                        $wallet = $store->wallet()->lockForUpdate()->findOrFail($wallet->id);
                        $wallet->deposit((float) $data['amount'], notes: 'Merchant wallet credited by an administrator');
                        $store->update(['balance' => $wallet->balance]);
                    });

                    $this->refreshFormData(['balance']);
                    Notification::make()->success()->title('تم شحن محفظة التاجر')->send();
                }),
            DeleteAction::make(),
            ForceDeleteAction::make(),
            RestoreAction::make(),
        ];
    }
}
