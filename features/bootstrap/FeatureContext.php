<?php

declare(strict_types=1);

use Behat\Behat\Context\Context;
use Behat\Gherkin\Node\PyStringNode;
use Behat\Hook\AfterScenario;
use Behat\Hook\BeforeScenario;
use Behat\Step\Given;
use Behat\Step\Then;
use Behat\Step\When;
use Symfony\Component\Filesystem\Filesystem;
use Symfony\Component\Process\Process;

/**
 * Runs Behat with this extension on a small Magento project and checks its output.
 *
 * Each scenario gets a fresh project in a temporary folder. It has its own app/code, app/etc/config.php, var and
 * generated folders, and uses the vendor folder of build/magento (made by tests/install-magento), where Behat and this
 * extension are installed. The steps write its modules, feature, context and configuration (behat.php), then run Behat.
 *
 * Scenarios about built images run Behat against build/magento-compiled instead, which has compiled DI.
 */
class FeatureContext implements Context
{
    private const MAGENTO_PROJECT = __DIR__ . '/../../build/magento';

    private const COMPILED_MAGENTO_PROJECT = __DIR__ . '/../../build/magento-compiled';

    private readonly Filesystem $filesystem;

    private const OLD_FINGERPRINT = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

    private const SYMLINKED_FINGERPRINT = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

    private string $workingDirectory;

    /** @var list<string> */
    private array $enabledModules = [];

    private string $behatProject = self::MAGENTO_PROJECT;

    /** @var array<string, string> file path => hash of the files in the compiled project's generated and var folders */
    private array $compiledProjectFilesBefore = [];

    private ?Process $behatProcess = null;

    public function __construct()
    {
        $this->filesystem = new Filesystem();
    }

    #[BeforeScenario]
    public function createMagentoProject(): void
    {
        if (!is_dir(self::MAGENTO_PROJECT . '/vendor')) {
            throw new RuntimeException('The Magento project for the tests is missing: run tests/install-magento first.');
        }

        $this->workingDirectory = sys_get_temp_dir() . '/behat-magento2-extension-test-' . bin2hex(random_bytes(6));
        $this->enabledModules = [];
        $this->behatProject = self::MAGENTO_PROJECT;
        $this->compiledProjectFilesBefore = [];
        $this->behatProcess = null;

        $magento = realpath(self::MAGENTO_PROJECT);
        assert($magento !== false);
        $project = $this->workingDirectory;

        foreach (['app/code', 'var', 'generated', 'pub', 'features/bootstrap'] as $folder) {
            $this->filesystem->mkdir($project . '/' . $folder);
        }

        foreach (['app/bootstrap.php', 'app/etc/di.xml', 'app/etc/NonComposerComponentRegistration.php', 'app/etc/vendor_path.php'] as $file) {
            $this->filesystem->copy($magento . '/' . $file, $project . '/' . $file);
        }

        $this->filesystem->symlink($magento . '/vendor', $project . '/vendor');
        $this->filesystem->symlink($magento . '/lib', $project . '/lib');

        // Magento's caches on, as in a real project (without env.php every cache type is off): so the tests notice when
        // the extension would use an out-of-date cached DI configuration
        $this->filesystem->dumpFile($project . '/app/etc/env.php', <<<'PHP'
            <?php

            return [
                'cache_types' => [
                    'config' => 1, 'layout' => 1, 'block_html' => 1, 'collections' => 1, 'reflection' => 1, 'db_ddl' => 1,
                    'compiled_config' => 1, 'eav' => 1, 'customer_notification' => 1, 'config_integration' => 1,
                    'config_integration_api' => 1, 'full_page' => 1, 'config_webservice' => 1, 'translate' => 1,
                ],
            ];

            PHP);

        // Only this project's own modules: the modules of build/magento are registered by its Composer autoloader
        $this->filesystem->dumpFile(
            $project . '/app/etc/registration_globlist.php',
            "<?php\n\nreturn ['app/code/*/*/registration.php'];\n"
        );

        // The Composer autoloader of build/magento only knows build/magento/app/code: add this project's folders
        $autoload = file_get_contents($magento . '/app/autoload.php');
        assert($autoload !== false);
        $this->filesystem->dumpFile($project . '/app/autoload.php', $autoload . <<<'PHP'

            $composerAutoloader->add('', [BP . '/app/code/', BP . '/generated/code/'], true);
            require BP . '/app/etc/NonComposerComponentRegistration.php';

            PHP);
    }

    #[AfterScenario]
    public function removeMagentoProject(): void
    {
        // removes the vendor and lib symlinks, not the folders they point to
        $this->filesystem->remove($this->workingDirectory);
    }

    #[Given('I have a Magento module called :module')]
    public function iHaveAMagentoModuleCalled(string $module): void
    {
        $this->filesystem->dumpFile($this->modulePath($module) . '/registration.php', sprintf(<<<'PHP'
            <?php

            use Magento\Framework\Component\ComponentRegistrar;

            ComponentRegistrar::register(ComponentRegistrar::MODULE, '%s', __DIR__);

            PHP, $module));

        $this->filesystem->dumpFile($this->modulePath($module) . '/etc/module.xml', sprintf(<<<'XML'
            <?xml version="1.0"?>
            <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:Module/etc/module.xsd">
                <module name="%s"/>
            </config>

            XML, $module));

        $this->enabledModules[] = $module;
    }

    #[Given('the Magento module :module is enabled')]
    public function theMagentoModuleIsEnabled(string $module): void
    {
        $this->enabledModules[] = $module;
    }

    #[Given('I have the class :class:')]
    #[Given('I have the interface :class:')]
    public function iHaveTheClass(string $class, PyStringNode $code): void
    {
        $this->filesystem->dumpFile(
            $this->workingDirectory . '/app/code/' . str_replace('\\', '/', $class) . '.php',
            $code->getRaw()
        );
    }

    #[Given('the :module module has the file :file:')]
    public function theModuleHasTheFile(string $module, string $file, PyStringNode $content): void
    {
        $this->filesystem->dumpFile($this->modulePath($module) . '/' . $file, $content->getRaw());
    }

    #[Given('the :module module has the DI configuration:')]
    public function theModuleHasTheDiConfiguration(string $module, PyStringNode $xml): void
    {
        $this->filesystem->dumpFile($this->modulePath($module) . '/etc/di.xml', $xml->getRaw());
    }

    #[Given('the :module module has the DI configuration for the :area area:')]
    public function theModuleHasTheDiConfigurationForTheArea(string $module, string $area, PyStringNode $xml): void
    {
        $this->filesystem->dumpFile($this->modulePath($module) . '/etc/' . $area . '/di.xml', $xml->getRaw());
    }

    #[Given('I have the DI file :path:')]
    public function iHaveTheDiFile(string $path, PyStringNode $xml): void
    {
        $this->filesystem->dumpFile($this->workingDirectory . '/' . $path, $xml->getRaw());
    }

    #[Given('I have the test class :class:')]
    public function iHaveTheTestClass(string $class, PyStringNode $code): void
    {
        // features/bootstrap is where Behat autoloads the classes of the tests from
        $this->filesystem->dumpFile(
            $this->workingDirectory . '/features/bootstrap/' . str_replace('\\', '/', $class) . '.php',
            $code->getRaw()
        );
    }

    #[Given('the Magento project has no app\/etc\/env.php')]
    public function theMagentoProjectHasNoEnvPhp(): void
    {
        $this->filesystem->remove($this->workingDirectory . '/app/etc/env.php');
    }

    #[Given('the Magento project has the app\/etc\/env.php:')]
    public function theMagentoProjectHasTheEnvPhp(PyStringNode $content): void
    {
        $this->filesystem->dumpFile($this->workingDirectory . '/app/etc/env.php', $content->getRaw());
    }

    #[Given('Composer asked the Magento project to make its generated classes again')]
    public function composerAskedTheMagentoProjectToMakeItsGeneratedClassesAgain(): void
    {
        // what Magento's Composer plugin does after it installs or updates packages
        $this->filesystem->dumpFile($this->workingDirectory . '/var/.regenerate', '');
    }

    #[Given('I have the configuration:')]
    public function iHaveTheConfiguration(PyStringNode $config): void
    {
        $compiledProject = realpath(self::COMPILED_MAGENTO_PROJECT);

        $this->filesystem->dumpFile(
            $this->workingDirectory . '/behat.php',
            str_replace('%compiled_magento_project%', $compiledProject !== false ? $compiledProject : '', $config->getRaw())
        );
    }

    #[Given('I have the feature:')]
    public function iHaveTheFeature(PyStringNode $content): void
    {
        $this->filesystem->dumpFile($this->workingDirectory . '/features/feature.feature', $content->getRaw());
    }

    #[Given('I have the context:')]
    public function iHaveTheContext(PyStringNode $definition): void
    {
        $this->iHaveTheContextFile('FeatureContext.php', $definition);
    }

    #[Given('I have the context file :file:')]
    public function iHaveTheContextFile(string $file, PyStringNode $definition): void
    {
        $this->filesystem->dumpFile($this->workingDirectory . '/features/bootstrap/' . $file, $definition->getRaw());
    }

    #[Given('I have a feature with :count scenarios')]
    public function iHaveAFeatureWithScenarios(int $count): void
    {
        $scenarios = '';
        for ($number = 1; $number <= $count; $number++) {
            $scenarios .= sprintf("\n  Scenario: Scenario %d\n    When I record the memory usage\n", $number);
        }

        $this->filesystem->dumpFile($this->workingDirectory . '/features/feature.feature', "Feature: Many scenarios\n" . $scenarios);
    }

    #[Given('Behat runs with the compiled Magento project')]
    public function behatRunsWithTheCompiledMagentoProject(): void
    {
        if (!is_dir(self::COMPILED_MAGENTO_PROJECT . '/generated/metadata')) {
            throw new RuntimeException('The compiled Magento project is missing: run tests/install-magento first.');
        }

        $this->behatProject = self::COMPILED_MAGENTO_PROJECT;
        $this->compiledProjectFilesBefore = $this->hashCompiledProjectFiles();

        // Behat loads the vendor/autoload.php of the folder it runs in, which would be the other project's: here the
        // folder only holds the Behat files, and the configuration points at the compiled project's bootstrap file
        $this->filesystem->remove([$this->workingDirectory . '/vendor', $this->workingDirectory . '/lib']);
    }

    #[When('I run Behat')]
    public function iRunBehat(): void
    {
        $modules = array_map(
            fn (string $module): string => sprintf("        '%s' => 1,\n", $module),
            array_unique($this->enabledModules)
        );
        $this->filesystem->dumpFile(
            $this->workingDirectory . '/app/etc/config.php',
            "<?php\n\nreturn [\n    'modules' => [\n" . implode('', $modules) . "    ],\n];\n"
        );

        $this->behatProcess = new Process(
            [PHP_BINARY, $this->behatProject . '/vendor/bin/behat', '--no-interaction', '--strict'],
            $this->workingDirectory,
            null,
            null,
            300
        );
        $this->behatProcess->run();
    }

    private function itShouldPass(): void
    {
        if ($this->getBehatProcess()->getExitCode() !== 0) {
            throw new RuntimeException(sprintf(
                "Behat was expected to pass, but it failed with exit code %d.\nOutput:\n%s",
                $this->getBehatProcess()->getExitCode(),
                $this->getOutput()
            ));
        }
    }

    #[Then('it should pass with :message')]
    public function itShouldPassWith(string $message): void
    {
        $this->itShouldPass();
        $this->iShouldSeeTheMessage($message);
    }

    #[Then('it should fail with :message')]
    public function itShouldFailWith(string $message): void
    {
        if ($this->getBehatProcess()->getExitCode() === 0) {
            throw new RuntimeException(sprintf("Behat was expected to fail, but it passed.\nOutput:\n%s", $this->getOutput()));
        }

        $this->iShouldSeeTheMessage($message);
    }

    #[Then('I should see the message :message')]
    public function iShouldSeeTheMessage(string $message): void
    {
        if (!str_contains($this->getOutput(), $message)) {
            throw new RuntimeException(sprintf(
                "Behat output did not contain the message \"%s\".\nOutput:\n%s",
                $message,
                $this->getOutput()
            ));
        }
    }

    #[Then('nothing was written to the generated and var folders of the Magento project')]
    public function nothingWasWrittenToTheGeneratedAndVarFolders(): void
    {
        $files = array_merge(
            array_keys($this->hashFiles($this->workingDirectory . '/generated')),
            array_keys($this->hashFiles($this->workingDirectory . '/var'))
        );

        if ($files !== []) {
            throw new RuntimeException(sprintf("Files were written into the Magento project:\n%s", implode("\n", $files)));
        }
    }

    #[Given('the cache folder :folder has an old fingerprint folder, another folder, and a symlink to a folder outside it')]
    public function theCacheFolderHasAnOldFingerprintFolderAnotherFolderAndASymlink(string $folder): void
    {
        $projectFolder = $this->projectCacheFolder($folder);
        $this->filesystem->dumpFile($projectFolder . '/' . self::OLD_FINGERPRINT . '/var/cache/entry', 'old');
        $this->filesystem->dumpFile($projectFolder . '/notes/notes.txt', 'mine');
        $this->filesystem->dumpFile($this->workingDirectory . '/outside/precious.txt', 'mine');
        // named like a fingerprint folder
        $this->filesystem->symlink($this->workingDirectory . '/outside', $projectFolder . '/' . self::SYMLINKED_FINGERPRINT);
        $this->filesystem->symlink($this->workingDirectory . '/outside', $projectFolder . '/' . self::OLD_FINGERPRINT . '/var/link');
    }

    #[Then('only the old fingerprint folder was removed from the cache folder :folder')]
    public function onlyTheOldFingerprintFolderWasRemoved(string $folder): void
    {
        $projectFolder = $this->projectCacheFolder($folder);
        $problems = array_filter([
            file_exists($projectFolder . '/' . self::OLD_FINGERPRINT) ? 'the old fingerprint folder is still there' : null,
            !is_file($projectFolder . '/notes/notes.txt') ? 'the other folder was removed' : null,
            !is_link($projectFolder . '/' . self::SYMLINKED_FINGERPRINT) ? 'the symlink was removed' : null,
            !is_file($this->workingDirectory . '/outside/precious.txt') ? 'the folder the symlink points to was emptied' : null,
        ]);

        if ($problems !== []) {
            throw new RuntimeException(implode(', ', $problems));
        }
    }

    #[Then('Magento wrote its cache into the cache folder :folder')]
    public function magentoWroteItsCacheIntoTheCacheFolder(string $folder): void
    {
        // <cache folder>/<project>/<DI fingerprint>/var/cache
        $cacheFolders = glob($this->workingDirectory . '/' . $folder . '/*/*/var/cache');

        if ($cacheFolders === false || $cacheFolders === [] || $this->hashFiles($cacheFolders[0]) === []) {
            throw new RuntimeException(sprintf('There is no cache in the cache folder %s.', $folder));
        }
    }

    #[Then('the Magento project\'s log :file contains :text')]
    public function theMagentoProjectsLogContains(string $file, string $text): void
    {
        $path = $this->workingDirectory . '/var/log/' . $file;
        $content = is_file($path) ? file_get_contents($path) : false;

        if ($content === false || !str_contains($content, $text)) {
            throw new RuntimeException(sprintf('The log %s does not contain "%s".', $path, $text));
        }
    }

    #[Then('the Magento project still has its var\/.regenerate flag')]
    public function theMagentoProjectStillHasItsRegenerateFlag(): void
    {
        if (!is_file($this->workingDirectory . '/var/.regenerate')) {
            throw new RuntimeException('The var/.regenerate flag of the Magento project was removed');
        }
    }

    #[Then('the compiled Magento project is unchanged')]
    public function theCompiledMagentoProjectIsUnchanged(): void
    {
        $after = $this->hashCompiledProjectFiles();

        if ($after !== $this->compiledProjectFilesBefore) {
            throw new RuntimeException(sprintf(
                "Files in the generated or var folder changed:\n%s",
                implode("\n", array_keys(array_merge(
                    array_diff_assoc($after, $this->compiledProjectFilesBefore),
                    array_diff_assoc($this->compiledProjectFilesBefore, $after)
                )))
            ));
        }
    }

    /**
     * @return array<string, string>
     */
    private function hashCompiledProjectFiles(): array
    {
        $this->filesystem->mkdir(self::COMPILED_MAGENTO_PROJECT . '/var');

        return array_merge(
            $this->hashFiles(self::COMPILED_MAGENTO_PROJECT . '/generated'),
            $this->hashFiles(self::COMPILED_MAGENTO_PROJECT . '/var')
        );
    }

    private function modulePath(string $module): string
    {
        return $this->workingDirectory . '/app/code/' . str_replace('_', '/', $module);
    }

    /**
     * @return array<string, string>
     */
    private function hashFiles(string $folder): array
    {
        $hashes = [];
        $files = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($folder, FilesystemIterator::SKIP_DOTS));

        foreach ($files as $file) {
            assert($file instanceof SplFileInfo);
            $hash = md5_file($file->getPathname());
            $hashes[$file->getPathname()] = $hash !== false ? $hash : '';
        }

        ksort($hashes);

        return $hashes;
    }

    private function getOutput(): string
    {
        return $this->getBehatProcess()->getOutput() . $this->getBehatProcess()->getErrorOutput();
    }

    private function getBehatProcess(): Process
    {
        if ($this->behatProcess === null) {
            throw new LogicException('Behat has not run yet: run it with a "When I run Behat" step first.');
        }

        return $this->behatProcess;
    }

    /**
     * The project's folder in a cache folder: named by a hash of the project's root folder (see CacheFolder)
     */
    private function projectCacheFolder(string $folder): string
    {
        $bootstrap = realpath($this->workingDirectory . '/app/bootstrap.php');
        assert($bootstrap !== false);

        return $this->workingDirectory . '/' . $folder . '/' . sha1(dirname($bootstrap, 2));
    }
}
