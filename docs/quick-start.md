# Quick start

## Requirements

- PHP 8.2 or newer
- Behat 4
- Magento Open Source or Adobe Commerce 2.4.7, 2.4.8 or 2.4.9

On Behat 3, use version 2 of the extension.

## Installation

In your Magento project:

```bash
composer require --dev behat/behat bex/behat-magento2-extension
```

## Configuration

Create a `behat.php` in the Magento root folder. It enables the extension, and its suite uses Magento:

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
            'magento' => [],
        ]))
);
```

With this configuration:

- the extension starts Magento for the `default` suite (it has a `magento` setting), using `app/bootstrap.php`
- Behat asks the extension for every class or interface argument of your contexts and steps

## A first scenario

A scenario that checks the setup: Magento is running, and its services reach your context.

`features/setup.feature`:

```gherkin
Feature: Behat runs with Magento

  Scenario: Magento is running
    Then Magento runs in the "global" area
```

`features/bootstrap/FeatureContext.php`:

```php
<?php

use Behat\Behat\Context\Context;
use Behat\Step\Then;
use Magento\Framework\App\State;

class FeatureContext implements Context
{
    public function __construct(private readonly State $state)
    {
    }

    #[Then('Magento runs in the :area area')]
    public function magentoRunsInTheArea(string $area): void
    {
        if ($this->state->getAreaCode() !== $area) {
            throw new RuntimeException(sprintf('Magento runs in the %s area', $this->state->getAreaCode()));
        }
    }
}
```

Run it:

```bash
vendor/bin/behat
```

The extension creates `State` with Magento's object manager, as Magento itself would, and the scenario passes. Next:

- [Configuration](configuration.md): the bootstrap file and the suite settings
- [Injecting services](injecting-services.md): every way to get Magento services into your contexts
- [Areas and test doubles](areas-and-test-doubles.md): replacing services for your tests
- [magento2-bdd-example](https://github.com/tkotosz/magento2-bdd-example): a complete Magento project tested at four
  levels with this extension
