<?php

namespace Fixture\BuiltImage\Plugin;

use Fixture\BuiltImage\Service\Greeting;

class ExclaimPlugin
{
    public function afterText(Greeting $subject, string $result): string
    {
        return $result . '!';
    }
}
