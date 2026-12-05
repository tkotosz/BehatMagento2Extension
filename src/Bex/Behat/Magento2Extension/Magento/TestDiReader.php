<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Config\ReaderInterface;
use Magento\Framework\ObjectManager\Config\Reader\DomFactory;

/**
 * The DI reader of Magento's plugin list, which also knows the suite's DI files, as one extra scope
 *
 * The plugin list reads the plugins of each scope (primary, global, the area) from the modules' di.xml files. With
 * this reader, the scope SCOPE gives the plugins of the suite's DI files, and every other scope works as before.
 */
final class TestDiReader implements ReaderInterface
{
    public const SCOPE = 'bex_magento2_test_di';

    /** @var array<mixed>|null */
    private ?array $testDiConfig = null;

    /**
     * @param list<string> $files absolute paths of the suite's DI files
     */
    public function __construct(
        private readonly ReaderInterface $reader,
        private readonly DomFactory $readerFactory,
        private readonly array $files = [],
    ) {
    }

    /**
     * @param string|null $scope
     * @return array<mixed>
     */
    public function read($scope = null): array
    {
        if ($scope !== self::SCOPE) {
            return $this->reader->read($scope);
        }

        if ($this->testDiConfig === null) {
            $this->testDiConfig = $this->files === []
                ? []
                : $this->readerFactory->create(['fileResolver' => new DiFileList($this->files)])->read(self::SCOPE);
        }

        return $this->testDiConfig;
    }
}
