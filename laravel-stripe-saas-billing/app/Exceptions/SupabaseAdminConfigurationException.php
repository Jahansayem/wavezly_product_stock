<?php

namespace App\Exceptions;

use RuntimeException;

class SupabaseAdminConfigurationException extends RuntimeException
{
    public static function missing(): self
    {
        return new self(
            'Supabase admin integration is not configured. Add SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY to the Laravel app .env file.'
        );
    }
}
