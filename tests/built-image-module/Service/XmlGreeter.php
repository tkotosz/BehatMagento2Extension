<?php

namespace Fixture\BuiltImage\Service;

class XmlGreeter implements GreeterInterface
{
    public function greet(): string
    {
        return 'xml';
    }
}
