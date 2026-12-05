# Behat Magento 2 Extension

The Behat Magento 2 Extension lets your Behat contexts use Magento 2 services. Magento's object manager creates them,
so they follow your modules' DI configuration. For a test suite you can replace services with test doubles in extra
di.xml files, like `etc/test/di.xml`.

- Every scenario gets a new object manager, so no service state carries over between scenarios.
- Magento doesn't have to be installed: the DI configuration comes from the code, without a database.
- The DI configuration always comes from the di.xml files, also in a built project with compiled DI (like a Docker
  image), so tests behave the same everywhere.

```{toctree}
:maxdepth: 2

quick-start
configuration
injecting-services
areas-and-test-doubles
isolation
built-projects
upgrading
```

## Links

- [GitHub repository](https://github.com/tkotosz/BehatMagento2Extension)
- [Packagist](https://packagist.org/packages/bex/behat-magento2-extension)
- [Behat documentation](https://docs.behat.org)
