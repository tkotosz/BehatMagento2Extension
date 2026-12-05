<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Behat\Testwork\Suite\Exception\SuiteConfigurationException;
use Behat\Testwork\Suite\Suite;

/**
 * The `magento` setting of a suite: the Magento area to run in, and the DI files to apply on top of it
 *
 * Example: ['area' => 'frontend', 'di' => ['features/bootstrap/di.xml']]. Both keys are optional; the area defaults to
 * global. The area `none` sets no area code, like bin/magento: for code that sets the area itself. DI file paths are
 * relative to the folder of the Behat configuration.
 */
final readonly class SuiteSettings
{
    private const SETTING = 'magento';

    private const DEFAULT_AREA = 'global';

    /**
     * Area setting for running without an area code, like bin/magento: the DI configuration is the global one
     */
    public const NO_AREA = 'none';

    /**
     * @param list<string> $diFiles
     */
    private function __construct(
        public string $area,
        public array $diFiles,
    ) {
    }

    public static function fromSuite(Suite $suite): self
    {
        if (!$suite->hasSetting(self::SETTING)) {
            return new self(self::DEFAULT_AREA, []);
        }

        $settings = $suite->getSetting(self::SETTING);

        if (!is_array($settings)) {
            throw self::invalid($suite, 'it must be an array, like [\'area\' => \'frontend\', \'di\' => [\'features/bootstrap/di.xml\']]');
        }

        $unknownKeys = array_diff(array_keys($settings), ['area', 'di']);
        if ($unknownKeys !== []) {
            throw self::invalid($suite, sprintf('unknown keys %s (allowed: area, di)', implode(', ', $unknownKeys)));
        }

        $area = $settings['area'] ?? self::DEFAULT_AREA;
        if (!is_string($area) || $area === '') {
            throw self::invalid($suite, 'area must be the code of a Magento area, like global, frontend or adminhtml, or none');
        }

        $diFiles = $settings['di'] ?? [];
        if (!is_array($diFiles) || !array_is_list($diFiles)) {
            throw self::invalid($suite, 'di must be a list of di.xml files, like [\'features/bootstrap/di.xml\']');
        }

        foreach ($diFiles as $diFile) {
            if (!is_string($diFile) || $diFile === '') {
                throw self::invalid($suite, 'di must only contain paths of di.xml files, like \'features/bootstrap/di.xml\'');
            }
        }

        return new self($area, $diFiles);
    }

    private static function invalid(Suite $suite, string $problem): SuiteConfigurationException
    {
        return new SuiteConfigurationException(
            sprintf('Invalid "%s" setting in the "%s" suite: %s.', self::SETTING, $suite->getName(), $problem),
            $suite->getName()
        );
    }
}
