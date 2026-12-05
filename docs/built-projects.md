# Built projects and CI

## Always the di.xml files

Magento normally uses the compiled DI in `generated/metadata` when it exists, after `setup:di:compile`. The extension
never does: it always reads the di.xml files, like Magento's developer mode, and also ignores the compiled plugin and
interception lists. That means:

- Tests behave the same locally (usually no compiled DI) and on a built project, like a Docker image or a Magento Cloud
  build.
- Out-of-date compiled DI on your machine doesn't affect the tests.
- The suite's DI files work on a built project without compiling them.

## Read-only `generated` folder

On a built project, the extension writes only to `var/cache`. It never changes `generated`, which can be read-only, as
it is in a Docker image or after a Magento Cloud build.

That matters for the classes Magento writes itself, instead of you:

- **factories**, like `FakeStockSourceFactory`, for creating new instances of a class
- **proxies**, like `FakeStockSource\Proxy`, for creating an instance only when it's used
- **interceptors**, like `StockIndicator\Interceptor`: for every class that has plugins, Magento writes a subclass
  that runs the plugins around the real methods

On your machine, Magento writes these into `generated/code` the first time they're needed. On a built project,
`setup:di:compile` wrote them during the build, and only the ones your modules' code and configuration asked for. When
`generated` is read-only, Magento can't add any later, and fails when it needs one that's missing. With the suite's DI
files, that happens in three cases:

1. **A plugin on a test double**, like on `FakeStockSource`: it needs `FakeStockSource\Interceptor`, which the build
   never saw.
2. **A factory or proxy of a test double**, like code asking for `FakeStockSourceFactory`.
3. **A plugin on one of your module's classes that had no plugins at build time**: that class needs an interceptor too,
   and the build didn't write one.

Everything else needs nothing generated: preferences, constructor arguments and virtual types work on any built
project, and so do test doubles in `features/bootstrap`. For the three cases above, run those suites where `generated`
is writable, like on your machine or in a CI job that installs the project itself.

## No database needed

The extension needs Magento's code and `app/etc/config.php`, not an installed Magento. Suites whose test doubles
replace the database (see [Areas and test doubles](areas-and-test-doubles.md)) run without a database, search engine or
`app/etc/env.php`. That's handy in CI and right after building an image.

Magento Cloud's pipeline has no test stage. Run the tests in your own CI on the same code, or, as long as they need no
database, in a build hook after `setup:di:compile`: the build phase has no access to services.

## Caching

Like in Magento's developer mode, the DI configuration of the main area is cached in `var/cache`. After changing a
module's `etc/di.xml` or `etc/<area>/di.xml`, clean the `config` cache:

```bash
bin/magento cache:clean config
```

The suite's DI files are never cached.
