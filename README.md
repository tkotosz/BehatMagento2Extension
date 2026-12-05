BehatMagento2Extension
======================
[![License](https://poser.pugx.org/bex/behat-magento2-extension/license)](https://packagist.org/packages/bex/behat-magento2-extension)
[![Latest Stable Version](https://poser.pugx.org/bex/behat-magento2-extension/version)](https://packagist.org/packages/bex/behat-magento2-extension)
[![CI](https://github.com/tkotosz/BehatMagento2Extension/actions/workflows/ci.yml/badge.svg)](https://github.com/tkotosz/BehatMagento2Extension/actions/workflows/ci.yml)

BehatMagento2Extension lets your Behat contexts use Magento 2 services. Magento's object manager creates them, so they
follow your modules' DI configuration. For a test suite you can replace services with test doubles in extra di.xml
files, like `etc/test/di.xml`.

- Every scenario gets a new object manager, so no service state carries over between scenarios.
- Magento doesn't have to be installed: the DI configuration comes from the code, without a database.
- The DI configuration always comes from the di.xml files, also in a built project with compiled DI (like a Docker
  image), so tests behave the same everywhere.

Requirements
------------

- PHP 8.2 or newer
- Behat 4
- Magento Open Source or Adobe Commerce 2.4.7, 2.4.8 or 2.4.9

On Behat 3, use version 2 of this extension.

Installation
------------

```bash
composer require --dev bex/behat-magento2-extension
```

Setup
-----

Enable the extension and set the suite's `services` to the extension's service container in your `behat.php`:

```php
<?php

use Behat\Config\Config;
use Behat\Config\Extension;
use Behat\Config\Profile;
use Behat\Config\Suite;
use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

return (new Config())->withProfile(
    (new Profile('default'))
        ->withExtension(new Extension(Magento2Extension::class))
        ->withSuite(new Suite('default', [
            'contexts' => [FeatureContext::class],
            'services' => '@bex_magento2.service_container',
            'autowire' => true,
        ]))
);
```

The extension expects Magento's `app/bootstrap.php` in the folder of the Behat configuration. If it's somewhere else,
set its path (relative to that folder, or with `%paths.base%`):

```php
->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => 'magento/app/bootstrap.php']))
```

Suites that don't set `services` to the extension's container don't start Magento at all.

Using Magento services
----------------------

With `'autowire' => true`, Behat asks the extension for every argument with a class or interface type, in:

- context constructors
- step definitions
- transformations

```php
use Behat\Behat\Context\Context;
use Behat\Step\Then;
use Behat\Step\When;
use Magento\Catalog\Api\ProductRepositoryInterface;

class FeatureContext implements Context
{
    public function __construct(private readonly ProductRepositoryInterface $productRepository)
    {
    }

    #[When('I export the stock indicators')]
    public function iExportTheStockIndicators(StockIndicatorExporter $exporter): void
    {
        // ...
    }
}
```

Without autowiring, list the services as constructor arguments of the context:

```php
(new Suite('default', ['services' => '@bex_magento2.service_container']))
    ->addContext(FeatureContext::class, ['@Magento\Catalog\Api\ProductRepositoryInterface'])
```

Any class works, not just the ones in the DI configuration: the object manager fills in its constructor. So a helper
class in `features/bootstrap` can take Magento services in its constructor and be injected into your contexts, with no
configuration. Generated classes, like factories and proxies, work too.

Within one scenario, every injection of a service gets the same instance (Magento's shared instances), so a test double
you set up in one step is the one your code uses in the next.

Areas
-----

By default a suite runs in Magento's `global` area. To run it in another area, so that area's di.xml applies on top
of the global one, set it in the suite's `magento` setting:

```php
new Suite('default', [
    'contexts' => [FeatureContext::class],
    'services' => '@bex_magento2.service_container',
    'autowire' => true,
    'magento' => ['area' => 'frontend'],
])
```

The area has to exist in your project (`global`, `frontend`, `adminhtml`, `crontab`, `webapi_rest`, ...).

Replacing services with test doubles
------------------------------------

An override area is a folder of di.xml files, like `etc/test/di.xml`, that a suite applies on top of its area.
It isn't a real Magento area: Magento itself never reads it, and it doesn't need to be registered anywhere.

```xml
<!-- app/code/Acme/Stock/etc/test/di.xml -->
<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
    <preference for="Acme\Stock\Api\StockSourceInterface" type="Acme\Stock\Test\FakeStockSource"/>
</config>
```

```php
'magento' => ['area' => 'frontend', 'override_areas' => ['test']],
```

- Everything di.xml supports works: preferences, constructor arguments, virtual types, and plugins (also adding a
  plugin to a class that has none, or disabling one).
- With several override areas, they apply in the listed order, so a later one can change what an earlier one set.
- The override areas are read from the di.xml files every time Behat starts, never from Magento's cache, so changes
  apply right away.
- An override area that no enabled module has a di.xml for is an error, to catch typos.

The test double is shared within the scenario, so your context can take it as an argument and set it up:

```php
#[Given('the warehouse has :quantity of :sku')]
public function theWarehouseHas(int $quantity, string $sku, FakeStockSource $stockSource): void
{
    $stockSource->setQuantity($sku, $quantity);
}
```

With the preference above, a service asking for `StockSourceInterface` gets that same `FakeStockSource` in that
scenario.

Isolation
---------

After every scenario (and every example of a scenario outline) the extension builds a new object manager, so the next
scenario starts without any service instances. Building one is quick: the DI configuration of the suite is read only
once, when the suite starts.

The database is not reset: when your scenarios write to it, clean up in your contexts.

Built projects and CI
---------------------

Magento normally uses the compiled DI in `generated/metadata` when it exists (after `setup:di:compile`). This extension
never does: it always reads the di.xml files, like Magento's developer mode. So:

- Tests behave the same locally (no compiled DI) and on a built project, like a Docker image or a Magento Cloud build.
- Out-of-date compiled DI on your machine doesn't affect the tests.
- Override areas work on a built project without compiling them.

On a built project, the extension only writes to `var/cache`: it never changes `generated`, which can be read-only.
Classes that Magento generates (factories, proxies, interceptors) have to be in `generated/code` already then.
`setup:di:compile` skips `Test` folders, so on a read-only `generated` folder, keep test doubles that need generated
classes out of folders named `Test`.

Like in Magento's developer mode, the DI configuration of the main areas is cached in `var/cache`: after changing
a module's `etc/di.xml` or `etc/<area>/di.xml`, clean the `config` cache (`bin/magento cache:clean config`).

Upgrading to 3.0
----------------

Version 3 is a rewrite for Behat 4:

- Configuration is in `behat.php` (Behat 4 no longer reads `behat.yml`). The extension's config key is `bex_magento2`.
- The service container is now `@bex_magento2.service_container` (it was `@bex.magento2_extension.service_container`).
- `magento.area` only takes the area; override areas go in `magento.override_areas`. `area: [frontend, test]` becomes
  `['area' => 'frontend', 'override_areas' => ['test']]`. The `test` area no longer needs registering (the
  `tkotosz/test-area-magento2` module is no longer needed).
- Every scenario gets a new object manager. Before, services and test doubles kept their state for the whole suite.
- Compiled DI is no longer used: the DI configuration always comes from the di.xml files.
- Removed: the extension's `services` option (a separate Symfony container for helper services). Helper classes are
  now created by Magento's object manager, with their Magento services. Behat services like Mink are no longer
  injected into them.
- Removed: the special handling of the Page Object extension, and logging in an admin user in the `adminhtml` area.

Development
-----------

The tests run Behat with this extension on small Magento projects, without a database. They need Magento's code,
installed by `tests/install-magento` into `build/` from the [Mage-OS mirror](https://mirror.mage-os.org/) (no access
keys needed).

```bash
docker compose run --rm php composer update
docker compose run --rm php tests/install-magento
docker compose run --rm php bin/behat
docker compose run --rm php bin/phpstan
```

Another Magento line: `PHP_VERSION=8.3 MAGENTO_VERSION=2.4.8.* docker compose run --rm php tests/install-magento`.
