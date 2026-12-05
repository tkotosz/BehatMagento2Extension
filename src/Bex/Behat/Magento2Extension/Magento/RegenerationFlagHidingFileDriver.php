<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Code\GeneratedFiles;
use Magento\Framework\Filesystem\Driver\File;

/**
 * Magento's file driver, except that the project's var/.regenerate file doesn't exist for it (Magento creates drivers
 * by class name, without arguments, so it takes the project's root folder from Magento's BP constant)
 *
 * Composer sets that flag after it installs or updates packages, and the next object manager Magento makes removes the
 * flag and clears the generated folders (see GeneratedFiles::cleanGeneratedFiles()). The tests must not do that: the
 * flag belongs to the application, and the tests' generated classes are in the cache folder, which gets a new
 * fingerprint when Composer changes packages (see CacheFolder).
 */
final class RegenerationFlagHidingFileDriver extends File
{
    private readonly string $flag;

    public function __construct()
    {
        parent::__construct();

        // the project's root folder, which Magento's app/bootstrap.php defines
        $projectRoot = constant('BP');
        assert(is_string($projectRoot));
        $this->flag = rtrim($projectRoot, '/') . GeneratedFiles::REGENERATE_FLAG;
    }

    /**
     * @param string $path
     */
    public function isExists($path)
    {
        if (preg_replace('#/+#', '/', $path) === $this->flag) {
            return false;
        }

        return parent::isExists($path);
    }
}
