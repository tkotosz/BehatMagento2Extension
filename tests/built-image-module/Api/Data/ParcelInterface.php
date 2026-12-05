<?php

namespace Fixture\BuiltImage\Api\Data;

use Magento\Framework\Api\ExtensibleDataInterface;

/**
 * A data interface with extension attributes (see etc/extension_attributes.xml): setup:di:compile generates
 * ParcelExtensionInterface, ParcelExtension and their factory into the read-only generated folder
 */
interface ParcelInterface extends ExtensibleDataInterface
{
    /**
     * @return \Fixture\BuiltImage\Api\Data\ParcelExtensionInterface|null
     */
    public function getExtensionAttributes(): ?ParcelExtensionInterface;

    /**
     * @param \Fixture\BuiltImage\Api\Data\ParcelExtensionInterface $extensionAttributes
     * @return void
     */
    public function setExtensionAttributes(ParcelExtensionInterface $extensionAttributes): void;
}
