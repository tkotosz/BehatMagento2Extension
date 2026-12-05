<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

/**
 * The DI configuration of a suite, read from the di.xml files once when the suite starts
 *
 * Every scenario gets a new object manager built from this, so the XML is not read again for each scenario.
 */
final readonly class DiConfiguration
{
    /**
     * @param string $area the area code to set, or SuiteSettings::NO_AREA for none
     * @param array<mixed> $areaConfig DI configuration of the area (empty for the global area, which Magento always loads)
     * @param list<string> $testDiFiles absolute paths of the suite's DI files, in order
     * @param array<mixed> $testDiConfig DI configuration of the suite's DI files
     * @param array<string, true> $testPluginTypes the types that the suite's DI files declare plugins for
     */
    public function __construct(
        public string $area,
        public array $areaConfig,
        public array $testDiFiles,
        public array $testDiConfig,
        public array $testPluginTypes,
    ) {
    }
}
