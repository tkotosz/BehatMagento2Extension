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
            'magento' => ['area' => 'frontend', 'di' => ['features/bootstrap/di/test.xml']],
        ]))
);
```

- The `services` setting goes away: a suite uses Magento when it has a `magento` setting (`'magento' => []` for the
  defaults), and the extension gives it its service container. Suites without a `magento` setting don't start Magento
  anymore (in version 2, Magento started for every suite).
- Autowiring is on for suites that use Magento, so `autowire: true` goes away too. Set `'autowire' => false` to turn it
  off.
- `magento.area` only takes the area. The test overrides move out of the modules: see the next section.
  `area: [frontend, test]` becomes `['area' => 'frontend', 'di' => ['features/bootstrap/di/test.xml']]`, and
  `area: test` becomes `['di' => ['features/bootstrap/di/test.xml']]`.
- The extension's configuration key is `bex_magento2`; its `bootstrap` option is unchanged.

## The test DI configuration

Version 2 read the test overrides from an extra Magento area, `etc/test/di.xml` in each module, which had to be
registered (the `tkotosz/test-area-magento2` module or your own `AreaList` entry). Version 3 reads di.xml files that the
suite lists, so the overrides live with the tests:

1. Merge the `etc/test/di.xml` files of your modules into one or more files next to your tests, like
   `features/bootstrap/di/test.xml` (same format), and list them in the suite's `di` setting.
2. Optionally move the test doubles next to the tests too, into `features/bootstrap` (see
   [Where to put test doubles](areas-and-test-doubles.md#where-to-put-test-doubles)).
3. Remove the `etc/test` folders and the test-area module (or your `AreaList` entry).

## Behavior

- **Every scenario gets a new object manager.** In version 2, services and test doubles kept their state for the whole
  suite. Scenarios that relied on state from an earlier scenario need to set it up themselves now.
- **Compiled DI is no longer used.** The DI configuration always comes from the di.xml files (see
  [Built projects and CI](built-projects.md)).
- **Plugins in the test DI files work**, also on classes that have no other plugins.
- **Generated classes and caches stay out of the project.** The tests' generated classes and caches go to a cache folder
  outside the project, and no cache needs cleaning (see [Built projects and CI](built-projects.md)).

## Removed

- The extension's `services` option: a separate Symfony container for helper services. Helper classes are now created
  by Magento's object manager, with their Magento services, without configuration (see
  [Injecting services](injecting-services.md#helper-classes)). The services of Behat and its extensions, like Mink, are
  injected into them, and into contexts and steps, by class or by id, without configuration (see
  [Services of Behat and its extensions](injecting-services.md#services-of-behat-and-its-extensions)).
- The special handling of the Page Object extension. `sensiolabs/behat-page-object-extension` only supports Behat 3;
  the page objects of `friends-of-behat/page-object-extension` work with version 3 (see
  [Page objects](injecting-services.md#page-objects)).
- Logging in an admin user and setting `isSecureArea` when the area is `adminhtml`. Magento allows deleting in that area
  anyway; for other areas, and for logging in an admin, see
  [Deleting data, and the logged-in admin](areas-and-test-doubles.md#deleting-data-and-the-logged-in-admin).
