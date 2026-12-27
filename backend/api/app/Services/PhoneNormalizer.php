<?php

namespace App\Services;

use InvalidArgumentException;

class PhoneNormalizer
{
    public function normalize(string $phone): string
    {
        $digits = preg_replace('/[^0-9]/', '', $phone) ?? '';

        if (preg_match('/^0(9\d{8})$/', $digits, $matches)) {
            return '0'.$matches[1];
        }

        if (preg_match('/^(?:251|00251)(9\d{8})$/', $digits, $matches)) {
            return '0'.$matches[1];
        }

        throw new InvalidArgumentException('Enter a valid Ethiopian mobile number.');
    }
}
