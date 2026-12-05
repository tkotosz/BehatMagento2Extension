# Configuration

## The extension

The extension has one option, `bootstrap`: the path of Magento's `app/bootstrap.php`. By default it's `app/bootstrap.php`
in the folder of the Behat configuration. Relative paths start from that folder, and `%paths.base%` works too:

```php
->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => 'magento/app/bootstrap.php']))
```

When the file doesn't exist, Behat stops with:

```text
Magento's bootstrap file was not found at <path>. Set its path in the bootstrap option of the extension.
```

## Suites that use Magento

A suite uses Magento when its `services` setting is the extension's service container:

```php
new Suite('default', [
    'contexts' => [FeatureContext::class],
    'services' => '@bex_magento2.service_container',
    'autowire' => true,
])
```

- `services`: Behat asks this container for the services of the suite's contexts (see [Injecting services](injecting-services.md)).
- `autowire`: Behat fills in class and interface arguments of context constructors, steps and transformations on its own.
  Without it, you list the services in the configuration.

Other suites don't start Magento at all, so a suite for plain PHP code can run next to Magento suites, and even when
Magento's bootstrap file is missing.

## The `magento` setting

The suite's `magento` setting chooses where the DI configuration comes from. Both keys are optional:

```php
'magento' => ['area' => 'frontend', 'override_areas' => ['test']],
```

| Key | Default | Meaning |
|---|---|---|
| `area` | `global` | The Magento area the suite runs in. Its `etc/<area>/di.xml` files apply on top of `etc/di.xml`. |
| `override_areas` | `[]` | Folders of extra di.xml files, like `etc/test/di.xml`, applied on top of the area in the listed order. |

See [Areas and test doubles](areas-and-test-doubles.md) for both.

Mistakes in the setting stop Behat with a message that names the suite and the problem, for example:

```text
Invalid "magento" setting in the "default" suite: unknown keys areas (allowed: area, override_areas).
The Magento area "storefront" does not exist. The areas of this project are: global, frontend, adminhtml, ...
The override area "tst" has no DI configuration: no enabled module has an etc/tst/di.xml file.
```

A suite with a `magento` setting must also use the extension's service container, otherwise the setting would have no
effect. Behat stops with an error then.

## Several suites

Each suite has its own area and override areas, and gets its own object managers:

```php
return (new Config())->withProfile(
    (new Profile('default'))
        ->withExtension(new Extension(Magento2Extension::class))
        ->withSuite(new Suite('application', [
            'contexts' => [ApplicationContext::class],
            'services' => '@bex_magento2.service_container',
            'autowire' => true,
            'magento' => ['override_areas' => ['test']],
        ]))
        ->withSuite(new Suite('integration', [
            'contexts' => [IntegrationContext::class],
            'services' => '@bex_magento2.service_container',
            'autowire' => true,
        ]))
);
```
