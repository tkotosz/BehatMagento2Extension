<?php

namespace Fixture\BuiltImage\Fake;

use Fixture\BuiltImage\Service\GreeterInterface;

class FakeGreeter implements GreeterInterface
{
    public function greet(): string
    {
        return 'fake';
    }
}
