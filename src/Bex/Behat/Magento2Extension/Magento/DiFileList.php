<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Config\FileResolverInterface;
use RuntimeException;

/**
 * Gives Magento's DI XML reader exactly the listed di.xml files, in order, instead of the ones of the modules
 */
final class DiFileList implements FileResolverInterface
{
    /**
     * @param list<string> $paths absolute paths
     */
    public function __construct(
        private readonly array $paths,
    ) {
    }

    /**
     * @param string $filename
     * @param string $scope
     * @return array<string, string> path => content
     */
    public function get($filename, $scope): array
    {
        $files = [];

        foreach ($this->paths as $path) {
            $content = is_file($path) ? file_get_contents($path) : false;

            if ($content === false) {
                throw new RuntimeException(sprintf('The DI file %s does not exist.', $path));
            }

            $files[$path] = $content;
        }

        return $files;
    }
}
