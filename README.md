BehatMagento2Extension
======================
[![License](https://poser.pugx.org/bex/behat-magento2-extension/license)](https://packagist.org/packages/bex/behat-magento2-extension)
[![Latest Stable Version](https://poser.pugx.org/bex/behat-magento2-extension/version)](https://packagist.org/packages/bex/behat-magento2-extension)
[![CI](https://github.com/tkotosz/BehatMagento2Extension/actions/workflows/ci.yml/badge.svg)](https://github.com/tkotosz/BehatMagento2Extension/actions/workflows/ci.yml)
[![Documentation](https://readthedocs.org/projects/behat-magento-2-extension/badge/?version=latest)](https://behat-magento-2-extension.readthedocs.io/)

BehatMagento2Extension lets your Behat contexts use Magento 2 services. Magento's object manager creates them, so they
follow your modules' DI configuration. For a test suite you can replace services with test doubles in di.xml files
that live with your tests.

- Every scenario gets a new object manager, so no service state carries over between scenarios.
- Magento doesn't have to be installed: the DI configuration comes from the code, without a database.
- The DI configuration always comes from the di.xml files, also in a built project with compiled DI (like a Docker
  image), so tests behave the same everywhere.
- The classes Magento generates for the tests and its caches stay out of your project, and no cache ever needs
  cleaning.
- The services of Behat and its extensions, like Mink, can be injected too, also into classes Magento creates.

Requirements
------------

- PHP 8.2 or newer
- Behat 4
- Magento Open Source or Adobe Commerce 2.4.7, 2.4.8 or 2.4.9

On Behat 3, use version 2 of this extension.

Installation
------------

```bash
composer require --dev bex/behat-magento2-extension
```

Setup
-----

Enable the extension in your `behat.php`, and give the suites that use Magento a `magento` setting:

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

Documentation
-------------

The documentation is at **https://behat-magento-2-extension.readthedocs.io/**:

- [Quick start](https://behat-magento-2-extension.readthedocs.io/en/latest/quick-start.html)
- [Configuration](https://behat-magento-2-extension.readthedocs.io/en/latest/configuration.html)
- [Injecting services](https://behat-magento-2-extension.readthedocs.io/en/latest/injecting-services.html)
- [Areas and test doubles](https://behat-magento-2-extension.readthedocs.io/en/latest/areas-and-test-doubles.html)
- [Testing a GraphQL API](https://behat-magento-2-extension.readthedocs.io/en/latest/graphql-api.html)
- [Isolation](https://behat-magento-2-extension.readthedocs.io/en/latest/isolation.html)
- [Built projects and CI](https://behat-magento-2-extension.readthedocs.io/en/latest/built-projects.html)
- [Upgrading to 3.0](https://behat-magento-2-extension.readthedocs.io/en/latest/upgrading.html)

Its source is in [docs/](docs/), Markdown pages built with Sphinx.

For a complete project, see [magento2-bdd-example](https://github.com/tkotosz/magento2-bdd-example): a Magento 2.4.9
project whose feature is tested at four levels with this extension, from plain domain objects to `bin/magento`, in a
Docker environment and in CI.

Development
-----------

You only need Docker. The tests run Behat with this extension on small Magento projects, without a database. They need
Magento's code, which `tests/install-magento` installs into `build/` from the [Mage-OS mirror](https://mirror.mage-os.org/)
(no access keys needed; the first install takes a few minutes, later ones reuse Composer's cache in `build/`).

By default it's Magento 2.4.9 on PHP 8.5:

```bash
docker compose run --rm php composer update
docker compose run --rm php tests/install-magento
docker compose run --rm php bin/behat
docker compose run --rm php bin/phpstan
```

One feature, or the scenarios whose name contains a text:

```bash
docker compose run --rm php bin/behat features/areas.feature
docker compose run --rm php bin/behat --name="An area that does not exist"
```

Another Magento line: set both versions for all the commands, as each PHP version has its own image, and the
dependencies are installed for it:

```bash
export PHP_VERSION=8.3 MAGENTO_VERSION=2.4.8.*
docker compose run --rm php composer update
docker compose run --rm php tests/install-magento
docker compose run --rm php bin/behat
```

`tests/install-magento` replaces the Magento projects in `build/` when the version changes. The supported combinations
are the ones in `.github/workflows/ci.yml`. On Magento 2.4.7 the scenarios tagged `@mink` are skipped: Behat 4's
MinkExtension needs Symfony 7.4, and Magento 2.4.7 uses 6.4.

The documentation, built into `docs/_build/html`:

```bash
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/app -w /app python:3.13-slim sh -c \
  'pip install -q --user -r docs/requirements.txt && python -m sphinx -W --keep-going docs docs/_build/html'
```
