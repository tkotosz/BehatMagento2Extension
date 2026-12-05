<?php

namespace Fixture\BuiltImage\Service;

class CompiledGreeter implements GreeterInterface
{
    public function greet(): string
    {
        return 'compiled';
    }
}
