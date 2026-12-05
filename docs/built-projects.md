# Built projects and CI

## Always the di.xml files

Magento normally uses the compiled DI in `generated/metadata` when it exists, after `setup:di:compile`. The extension
never does: it always reads the di.xml files, like Magento's developer mode, and also ignores the compiled plugin and
interception lists. That means:

- Tests behave the same locally (usually no compiled DI) and on a built project, like a Docker image or a Magento Cloud
  build.
- Out-of-date compiled DI on your machine doesn't affect the tests.
- The suite's DI files work on a built project without compiling them.

## Generated classes and caches stay out of the project

While the tests run, Magento writes files: classes it generates, caches, sessions, temporary files. The extension
points these to a cache folder outside the project, like Magento's own integration tests do with their sandbox. So
none of them end up in the project, or in an image built from it after running the tests, and the project's
`generated` folder can be read-only. Only Magento's logs stay in the project (see below).

Classes Magento generates are:

- **factories**, like `FakeStockSourceFactory`, for creating new instances of a class
- **proxies**, like `FakeStockSource\Proxy`, for creating an instance only when it's used
- **interceptors**, like `StockIndicator\Interceptor`: for every class that has plugins, Magento writes a subclass
  that runs the plugins around the real methods
- **extension attribute classes**, like `ProductExtensionInterface` and `ProductExtension`, with a getter and setter
  for every attribute in the modules' `etc/extension_attributes.xml`

Classes already in the project's `generated/code` (from `setup:di:compile`, or from running the shop) are used from
there. Only missing ones are generated, into the cache folder: for example the interceptor of a class that only gets a
plugin from the suite's DI files, or the factory of a test double. That also works on a built project where
`generated` is read-only.

### Caches

Magento's caches also go to the cache folder, as files, even when `app/etc/env.php` keeps them elsewhere, like in Redis:
the tests' cache entries never mix with the application's. Which cache types are on still comes from `env.php`
(without one, none are: see [No database needed](#no-database-needed)).

You never need to clean them. When Behat starts, the extension takes a fingerprint of everything the DI configuration
is made of: `app/etc/config.php`, `app/etc/env.php`, `app/etc/di.xml`, the `di.xml`, `module.xml` and
`extension_attributes.xml` files of every module, and Composer's list of installed packages
(`vendor/composer/installed.json`). When any of them changed, the tests get a new, empty cache folder (about 16 ms for
370 modules), and the previous one is removed: only the extension's own fingerprint folders are removed, never anything
else in the cache folder, and never through a symlink. The suite's own DI files are never cached at all.

The tests also leave Magento's `var/.regenerate` flag alone. Composer sets it after installing or updating packages, so
that the application clears its generated folders the next time it starts; the tests' generated classes are in the
cache folder, which starts empty after a Composer change anyway.

### Where it is

By default the cache folder is `behat-magento2-extension` in the system temp folder, usually
`/tmp/behat-magento2-extension`. Set another one with the extension's `cache_dir` option (see
[Configuration](configuration.md#the-extension)), for example a folder that your CI keeps between runs, or a Docker
volume: a container that starts with an empty `/tmp` starts with an empty cache, which works but takes longer.

Inside it, every Magento project gets its own folder, and in that, every DI fingerprint (see above):

```text
behat-magento2-extension/
└── 1919cd6e…/                  one folder per Magento project
    └── 70607cdc…/              one folder per DI fingerprint
        ├── generated/code/     classes Magento generated for the tests
        └── var/                Magento's caches
```

Deleting the cache folder is always safe: the next run makes a new one.

### Magento's logs

Magento's logs of the test runs go to the project's `var/log`, as usual, so you find them where you always look.
`var` is usually not part of a deployed build anyway: it's a writable folder, often mounted and shared between
servers.

## No database needed

The extension needs Magento's code and `app/etc/config.php`, not an installed Magento. Suites whose test doubles
replace the database (see [Areas and test doubles](areas-and-test-doubles.md)) run without a database, search engine or
`app/etc/env.php`. That's handy in CI and right after building an image.

Without an `app/etc/env.php`, though, all of Magento's cache types are off, so every scenario reads and merges the whole
DI configuration again. On a full Magento 2.4.9 project, a suite of 11 scenarios took 2.5 minutes that way, instead of
10 seconds (under a second once the cache is filled). An `env.php` that only turns the cache types on is enough; the
extension keeps the caches in its cache folder, as files:

```php
<?php

return [
    'cache_types' => [
        'config' => 1,
        'layout' => 1,
        'block_html' => 1,
        'collections' => 1,
        'reflection' => 1,
        'db_ddl' => 1,
        'compiled_config' => 1,
        'eav' => 1,
        'customer_notification' => 1,
        'config_integration' => 1,
        'config_integration_api' => 1,
        'graphql_query_resolver_result' => 1,
        'full_page' => 1,
        'config_webservice' => 1,
        'translate' => 1,
    ],
];
```

In CI, copy such a file to `app/etc/env.php` before running Behat (keep it outside `app/etc`, which is usually
ignored by Git).
