<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Behat\Testwork\Suite\Exception\SuiteConfigurationException;
use Behat\Testwork\Suite\Suite;

/**
 * The `magento` setting of a suite: which Magento area to run in, and which override areas to apply on top of it
 *
 * Example: ['area' => 'frontend', 'override_areas' => ['test']]. Both keys are optional; the area defaults to global.
 * The area `none` sets no area code, like bin/magento: for code that sets the area itself.
 */
final readonly class AreaSettings
{
    private const SETTING = 'magento';

    private const DEFAULT_AREA = 'global';

    /**
     * Area setting for running without an area code, like bin/magento: the DI configuration is the global one
     */
    public const NO_AREA = 'none';

    /**
     * @param list<string> $overrideAreas
     */
    private function __construct(
        public string $area,
        public array $overrideAreas,
    ) {
    }

    public static function fromSuite(Suite $suite): self
    {
        if (!$suite->hasSetting(self::SETTING)) {
            return new self(self::DEFAULT_AREA, []);
        }

        $settings = $suite->getSetting(self::SETTING);

        if (!is_array($settings)) {
            throw self::invalid($suite, 'it must be an array, like [\'area\' => \'frontend\', \'override_areas\' => [\'test\']]');
        }

        $unknownKeys = array_diff(array_keys($settings), ['area', 'override_areas']);
        if ($unknownKeys !== []) {
            throw self::invalid($suite, sprintf('unknown keys %s (allowed: area, override_areas)', implode(', ', $unknownKeys)));
        }

        $area = $settings['area'] ?? self::DEFAULT_AREA;
        if (!is_string($area) || $area === '') {
            throw self::invalid($suite, 'area must be the code of a Magento area, like global, frontend or adminhtml, or none');
        }

        $overrideAreas = $settings['override_areas'] ?? [];
        if (!is_array($overrideAreas) || !array_is_list($overrideAreas)) {
            throw self::invalid($suite, 'override_areas must be a list of area names, like [\'test\']');
        }

        foreach ($overrideAreas as $overrideArea) {
            if (!is_string($overrideArea) || $overrideArea === '') {
                throw self::invalid($suite, 'override_areas must only contain area names, like \'test\'');
            }
        }

        return new self($area, $overrideAreas);
    }

    private static function invalid(Suite $suite, string $problem): SuiteConfigurationException
    {
        return new SuiteConfigurationException(
            sprintf('Invalid "%s" setting in the "%s" suite: %s.', self::SETTING, $suite->getName(), $problem),
            $suite->getName()
        );
    }
}
