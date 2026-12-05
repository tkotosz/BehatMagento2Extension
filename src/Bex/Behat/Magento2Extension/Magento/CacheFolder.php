<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\Filesystem\DirectoryList;
use Magento\Framework\Component\ComponentRegistrar;
use RecursiveDirectoryIterator;
use RecursiveIteratorIterator;
use SplFileInfo;

/**
 * The folder Magento writes to while the tests run: generated classes, caches, logs, sessions, temporary files
 *
 * Like the sandbox of Magento's integration tests, it's outside the project: nothing the tests make ends up in the
 * project, or in an image built from it, and the project's own generated folder can stay read-only. Classes that are
 * already in the project's generated folder still come from there.
 *
 * Its location is <cache folder option>/<project>/<DI fingerprint> (by default the cache folder option is
 * behat-magento2-extension in the system temp folder). The fingerprint is a hash of
 * every file the DI configuration and the generated classes are made of (app/etc/config.php, env.php, the di.xml,
 * module.xml and extension_attributes.xml files of the modules), so when one of them changes, the tests get a new,
 * empty folder: Magento's caches and generated classes are never out of date. Folders of earlier fingerprints are
 * removed.
 */
final class CacheFolder
{
    private ?string $path = null;

    /**
     * @param string $baseFolder the folder of the extension's cache_dir option; this class uses a subfolder of it
     */
    public function __construct(
        private readonly string $projectRoot,
        private readonly string $baseFolder,
    ) {
    }

    /**
     * The folders to give Magento, as its filesystem directory paths (Bootstrap::INIT_PARAM_FILESYSTEM_DIR_PATHS)
     *
     * Needs Magento's components to be registered: call it after Magento's app/bootstrap.php was loaded.
     *
     * @return array<string, array{path: string}>
     */
    public function magentoDirectories(): array
    {
        $path = $this->path();
        $var = $path . '/var';

        return [
            DirectoryList::GENERATED_CODE => [DirectoryList::PATH => $path . '/generated/code'],
            DirectoryList::VAR_DIR => [DirectoryList::PATH => $var],
            DirectoryList::CACHE => [DirectoryList::PATH => $var . '/cache'],
            DirectoryList::LOG => [DirectoryList::PATH => $var . '/log'],
            DirectoryList::SESSION => [DirectoryList::PATH => $var . '/session'],
            DirectoryList::TMP => [DirectoryList::PATH => $var . '/tmp'],
            DirectoryList::UPLOAD => [DirectoryList::PATH => $var . '/upload'],
            DirectoryList::VAR_EXPORT => [DirectoryList::PATH => $var . '/export'],
            DirectoryList::VAR_IMPORT_EXPORT => [DirectoryList::PATH => $var . '/import_export'],
            DirectoryList::TMP_MATERIALIZATION_DIR => [DirectoryList::PATH => $var . '/view_preprocessed/pub/static'],
        ];
    }

    /**
     * The folder of the current DI fingerprint; needs Magento's components to be registered (see magentoDirectories())
     */
    public function path(): string
    {
        if ($this->path === null) {
            $projectFolder = $this->baseFolder . '/' . sha1($this->projectRoot);
            $this->path = $projectFolder . '/' . $this->diFingerprint();
            $this->removeOtherFingerprints($projectFolder, $this->path);
        }

        return $this->path;
    }

    private function diFingerprint(): string
    {
        $files = [
            $this->projectRoot . '/app/etc/config.php',
            $this->projectRoot . '/app/etc/env.php',
            $this->projectRoot . '/app/etc/di.xml',
            ...$this->glob($this->projectRoot . '/app/etc/*/di.xml'),
        ];

        foreach ((new ComponentRegistrar())->getPaths(ComponentRegistrar::MODULE) as $modulePath) {
            if (!is_string($modulePath)) {
                continue;
            }

            $files[] = $modulePath . '/etc/module.xml';
            $files[] = $modulePath . '/etc/di.xml';
            // the generated extension attribute classes (like ProductExtension) depend on it
            $files[] = $modulePath . '/etc/extension_attributes.xml';
            array_push($files, ...$this->glob($modulePath . '/etc/*/di.xml'));
        }

        $hashes = [];
        foreach ($files as $file) {
            $hash = is_file($file) ? md5_file($file) : false;
            $hashes[] = $file . ':' . ($hash !== false ? $hash : '-');
        }

        return sha1(implode("\n", $hashes));
    }

    /**
     * @return list<string>
     */
    private function glob(string $pattern): array
    {
        $files = glob($pattern);

        return $files !== false ? $files : [];
    }

    private function removeOtherFingerprints(string $projectFolder, string $current): void
    {
        foreach ($this->glob($projectFolder . '/*') as $folder) {
            if ($folder !== $current && is_dir($folder)) {
                $this->remove($folder);
            }
        }
    }

    private function remove(string $folder): void
    {
        $entries = new RecursiveIteratorIterator(
            new RecursiveDirectoryIterator($folder, RecursiveDirectoryIterator::SKIP_DOTS),
            RecursiveIteratorIterator::CHILD_FIRST
        );

        foreach ($entries as $entry) {
            assert($entry instanceof SplFileInfo);
            $entry->isDir() && !$entry->isLink() ? @rmdir($entry->getPathname()) : @unlink($entry->getPathname());
        }

        @rmdir($folder);
    }
}
