<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Listener;

use Behat\Testwork\EventDispatcher\Event\ExerciseCompleted;
use Behat\Testwork\EventDispatcher\Event\SuiteTested;
use Bex\Behat\Magento2Extension\Magento\ObjectManagerBuilder;
use Symfony\Component\Console\Output\OutputInterface;
use Symfony\Component\EventDispatcher\EventSubscriberInterface;

/**
 * Prints where Magento's logs are, when Magento wrote to them during the run
 *
 * Magento's logs (var/log) of the test runs are in the extension's cache folder, not in the project, where developers
 * would look first. So at the end of a run, the extension names the log files that got new lines.
 */
final class MagentoLogReport implements EventSubscriberInterface
{
    /** @var array<string, int>|null log file => size when the run started using Magento */
    private ?array $sizesBefore = null;

    private ?string $logFolder = null;

    public function __construct(
        private readonly ObjectManagerBuilder $objectManagerBuilder,
        private readonly OutputInterface $output,
    ) {
    }

    public static function getSubscribedEvents(): array
    {
        return [
            // after ObjectManagerLifecycle has started Magento for the suite (priority 0)
            SuiteTested::BEFORE => ['rememberLogSizes', -10],
            // after Behat's own summary
            ExerciseCompleted::AFTER => ['reportWrittenLogs', -1000],
        ];
    }

    public function rememberLogSizes(): void
    {
        if ($this->logFolder !== null) {
            return;
        }

        $this->logFolder = $this->objectManagerBuilder->logFolder();
        if ($this->logFolder !== null) {
            $this->sizesBefore = $this->logSizes($this->logFolder);
        }
    }

    public function reportWrittenLogs(): void
    {
        if ($this->logFolder === null || $this->sizesBefore === null) {
            return;
        }

        $writtenLogs = [];
        foreach ($this->logSizes($this->logFolder) as $file => $size) {
            if ($size > ($this->sizesBefore[$file] ?? 0)) {
                $writtenLogs[] = $file;
            }
        }

        if ($writtenLogs === []) {
            return;
        }

        $this->output->writeln('');
        $this->output->writeln("Magento wrote to its logs during this run:");
        foreach ($writtenLogs as $file) {
            $this->output->writeln('  ' . $file);
        }
    }

    /**
     * @return array<string, int>
     */
    private function logSizes(string $logFolder): array
    {
        $sizes = [];
        $files = glob($logFolder . '/*.log');

        foreach ($files !== false ? $files : [] as $file) {
            $size = filesize($file);
            $sizes[$file] = $size !== false ? $size : 0;
        }

        return $sizes;
    }
}
