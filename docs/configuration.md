# Configuration

## The extension

The extension has two options. Both are paths: relative paths start from the folder of the Behat configuration, and
`%paths.base%` works too.

```php
->withExtension(new Extension(Magento2Extension::class, [
    'bootstrap' => 'magento/app/bootstrap.php',
    'cache_dir' => 'var/behat-cache',
]))
```

| Option | Default | Meaning |
|---|---|---|
| `bootstrap` | `app/bootstrap.php` | Magento's `app/bootstrap.php`. |
| `cache_dir` | `behat-magento2-extension` in the system temp folder (usually `/tmp`) | The cache folder: where Magento writes its generated classes, caches and logs while the tests run (see [Built projects and CI](built-projects.md#where-it-is)). |

When the bootstrap file doesn't exist, Behat stops with:

```text
Magento's bootstrap file was not found at <path>. Set its path in the bootstrap option of the extension.
```

## Suites that use Magento

A suite uses Magento when it has a `magento` setting. `[]` means the defaults (see below):

```php
new Suite('default', [
    'contexts' => [FeatureContext::class],
    'magento' => [],
])
```

For such a suite, the extension:

- starts Magento, and gives the suite the extension's service container (Behat's `services` setting), which creates
  Magento services (see [Injecting services](injecting-services.md))
- turns on Behat's autowiring (the `autowire` setting), so Behat fills in the class and interface arguments of context
  constructors. Set `'autowire' => false` to list the constructor arguments in the configuration yourself, for
  example when another extension should create some of them.

Other suites don't start Magento at all, so a suite for plain PHP code can run next to Magento suites, and even when
Magento's bootstrap file is missing.

## The `magento` setting

The suite's `magento` setting chooses where the DI configuration comes from. Both keys are optional:

```php
'magento' => ['area' => 'frontend', 'di' => ['features/bootstrap/di/test.xml']],
```

| Key | Default | Meaning |
|---|---|---|
| `area` | `global` | The Magento area the suite runs in. Its `etc/<area>/di.xml` files apply on top of `etc/di.xml`. `none` sets no area code, like `bin/magento`. |
| `di` | `[]` | di.xml files of the tests, applied on top of the area in the listed order. Paths are relative to the folder of the Behat configuration. |

See [Areas and test doubles](areas-and-test-doubles.md) for both.

Mistakes in the setting stop Behat with a message that names the suite and the problem, for example:

```text
Invalid "magento" setting in the "default" suite: unknown keys areas (allowed: area, di).
The Magento area "storefront" does not exist. The areas of this project are: global, frontend, adminhtml, ...
The DI file /app/features/bootstrap/di/tst.xml does not exist.
```

A suite that uses Magento gets its services from Magento, so it can't have a `services` setting of its own. Behat stops
with an error then.

## Several suites

Each suite has its own area and DI files, and gets its own object managers:

```php
return (new Config())->withProfile(
    (new Profile('default'))
        ->withExtension(new Extension(Magento2Extension::class))
        ->withSuite(new Suite('application', [
            'contexts' => [ApplicationContext::class],
            'magento' => ['di' => ['features/bootstrap/di/test.xml']],
        ]))
        ->withSuite(new Suite('integration', [
            'contexts' => [IntegrationContext::class],
            'magento' => [],
        ]))
);
```
