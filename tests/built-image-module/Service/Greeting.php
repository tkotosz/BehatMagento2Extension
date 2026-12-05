<?php

namespace Fixture\BuiltImage\Service;

class Greeting
{
    public function __construct(private readonly GreeterInterface $greeter)
    {
    }

    public function text(): string
    {
        return $this->greeter->greet();
    }
}
