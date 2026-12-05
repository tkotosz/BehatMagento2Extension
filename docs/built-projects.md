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

Classes that Magento generates (factories, proxies, plugin interceptors) must already be in `generated/code` then,
because Magento can't write new ones. `setup:di:compile` generates them for your modules' classes only: not for test
doubles in `features/bootstrap`, and not for module folders named `Test`. Plain test doubles need nothing generated;
for one that does (it has a factory, a proxy or plugins), run the tests where `generated` is writable.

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
