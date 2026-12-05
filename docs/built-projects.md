# Built projects and CI

## Always the di.xml files

Magento normally uses the compiled DI in `generated/metadata` when it exists, after `setup:di:compile`. The extension
never does: it always reads the di.xml files, like Magento's developer mode, and also ignores the compiled plugin and
interception lists. That means:

- Tests behave the same locally (usually no compiled DI) and on a built project, like a Docker image or a Magento Cloud
  build.
- Out-of-date compiled DI on your machine doesn't affect the tests.
- The suite's DI files work on a built project without compiling them.

## Nothing is written into the project

While the tests run, Magento writes files: classes it generates, caches, logs, sessions, temporary files. The extension
points all of these to a cache folder outside the project, like Magento's own integration tests do with their sandbox.
So nothing the tests make ends up in the project, or in an image built from it after running the tests, and the
project's `generated` folder can be read-only.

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
the tests' cache entries never mix with the application's. Which cache types are on still comes from `env.php`.

You never need to clean them. When Behat starts, the extension takes a fingerprint of everything the DI configuration
is made of: `app/etc/config.php`, `app/etc/env.php`, `app/etc/di.xml`, and the `di.xml`, `module.xml` and
`extension_attributes.xml` files of every module. When any of them changed, the tests get a new, empty cache folder (about 16 ms for 370 modules), and the
previous one is removed. The suite's own DI files are never cached at all.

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
        └── var/                caches, and Magento's logs (var/log) of the test runs
```

Deleting the cache folder is always safe: the next run makes a new one.

### Magento's logs

Magento's log files of the test runs are in the cache folder too, in `var/log`, not in the project's `var/log`. That
covers Magento's own (`system.log`, `exception.log`, `debug.log`) and your modules' log files built on Magento's
`Magento\Framework\Logger\Handler\Base`, the usual way: a handler class extending it, or a virtual type of it in
`di.xml` with a `fileName` argument. So you don't have to look for them: when Magento wrote to its logs during a run, Behat ends with where they
are:

```text
Magento wrote to its logs during this run:
  /tmp/behat-magento2-extension/1919cd6e…/70607cdc…/var/log/system.log
```

Log handlers that aren't built on Magento's base class, like a Monolog `StreamHandler` given a path of its own, write
wherever they are configured to: often the project's `var/log`.

Delete it after changing the constructor of a class whose factory, proxy or interceptor is already in there: like
Magento's developer mode, the extension doesn't regenerate an existing class.

The same goes for classes in the project's own `generated/code`, which come first: if it holds extension attribute
classes from before you changed an `extension_attributes.xml`, the tests use those, as Magento itself would. Run
`setup:di:compile` again, or empty `generated/code`.

## No database needed

The extension needs Magento's code and `app/etc/config.php`, not an installed Magento. Suites whose test doubles
replace the database (see [Areas and test doubles](areas-and-test-doubles.md)) run without a database, search engine or
`app/etc/env.php`. That's handy in CI and right after building an image.
