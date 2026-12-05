# Upgrading to 3.0

Version 3 is a rewrite for Behat 4. Projects on Behat 3 keep using version 2.

## Configuration

Behat 4 reads `behat.php`, not `behat.yml`. A 2.x configuration like this:

```yaml
default:
  extensions:
    Bex\Behat\Magento2Extension: ~
  suites:
    application:
      autowire: true
      contexts:
        - FeatureContext
      services: '@bex.magento2_extension.service_container'
      magento:
        area: [frontend, test]
```

becomes:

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
        ->withSuite(new Suite('application', [
            'contexts' => [FeatureContext::class],
            'magento' => ['area' => 'frontend', 'override_areas' => ['test']],
        ]))
);
```

- The `services` setting goes away: a suite uses Magento when it has a `magento` setting (`'magento' => []` for the
  defaults), and the extension gives it its service container. Suites without a `magento` setting don't start Magento
  anymore (in version 2, Magento started for every suite).
- Autowiring is on for suites that use Magento, so `autowire: true` goes away too. Set `'autowire' => false` to turn it
  off.
- `magento.area` only takes the area. The extra areas go in `magento.override_areas`: `area: [frontend, test]` becomes
  `['area' => 'frontend', 'override_areas' => ['test']]`, and `area: test` becomes `['override_areas' => ['test']]`.
- The extension's configuration key is `bex_magento2`; its `bootstrap` option is unchanged.

## The test area

Override areas don't need registering anymore, so the `tkotosz/test-area-magento2` module (or your own `AreaList` entry
for `test`) is no longer needed. You can remove it.

## Behavior

- **Every scenario gets a new object manager.** In version 2, services and test doubles kept their state for the whole
  suite. Scenarios that relied on state from an earlier scenario need to set it up themselves now.
- **Compiled DI is no longer used.** The DI configuration always comes from the di.xml files (see
  [Built projects and CI](built-projects.md)).
- **Plugins in override areas work**, also on classes that have no other plugins.

## Removed

- The extension's `services` option: a separate Symfony container for helper services. Helper classes are now created
  by Magento's object manager, with their Magento services, without configuration (see
  [Injecting services](injecting-services.md#helper-classes)). Behat services like Mink are no longer injected into them.
- The special handling of the Page Object extension.
- Logging in an admin user when the area is `adminhtml`.
