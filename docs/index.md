# Behat Magento 2 Extension

The Behat Magento 2 Extension lets your Behat contexts use Magento 2 services. Magento's object manager creates them,
so they follow your modules' DI configuration. For a test suite you can replace services with test doubles in di.xml
files that live with your tests.

- Every scenario gets a new object manager, so no service state carries over between scenarios.
- Magento doesn't have to be installed: the DI configuration comes from the code, without a database.
- The DI configuration always comes from the di.xml files, also in a built project with compiled DI (like a Docker
  image), so tests behave the same everywhere.
- The classes Magento generates for the tests and its caches stay out of your project, and no cache ever needs
  cleaning.

```{toctree}
:maxdepth: 2

quick-start
configuration
injecting-services
areas-and-test-doubles
graphql-api
isolation
built-projects
upgrading
```

## Links

- [GitHub repository](https://github.com/tkotosz/BehatMagento2Extension)
- [Packagist](https://packagist.org/packages/bex/behat-magento2-extension)
- [Example project](https://github.com/tkotosz/magento2-bdd-example): a Magento project whose feature is tested at four
  levels with this extension, in a Docker environment and in CI
- [Behat documentation](https://docs.behat.org)
