# Injecting services

Suites that use Magento get the extension's service container. It uses class and interface names as service ids. Magento's object manager creates the
services, so they follow the DI configuration of the suite's area and DI files: preferences, constructor
arguments, virtual types and plugins.

## Context constructors

```php
use Behat\Behat\Context\Context;
use Magento\Catalog\Api\ProductRepositoryInterface;

class FeatureContext implements Context
{
    public function __construct(private readonly ProductRepositoryInterface $productRepository)
    {
    }
}
```

Behat fills in the constructor: the extension turns on autowiring for suites that use Magento. With
`'autowire' => false`, list the services in the configuration instead, with an `@` in front:

```php
(new Suite('default', ['magento' => [], 'autowire' => false]))
    ->addContext(FeatureContext::class, ['@Magento\Catalog\Api\ProductRepositoryInterface'])
```

## Step arguments

A step can also ask for services, after the arguments that come from the step text. Behat always fills these in,
whatever the `autowire` setting:

```php
#[When('I export the stock of :sku')]
public function iExportTheStockOf(string $sku, StockExporter $stockExporter): void
{
    $stockExporter->export($sku);
}
```

## Transformations

The same works in transformations:

```php
#[Transform(':product')]
public function productFromSku(string $sku, ProductRepositoryInterface $productRepository): ProductInterface
{
    return $productRepository->get($sku);
}
```

## Helper classes

Any class works, not just the ones in the DI configuration: the object manager fills in its constructor. So a helper
class in `features/bootstrap` can take Magento services in its constructor, and your contexts can take the helper,
with no configuration:

```php
class PriceAssertions
{
    public function __construct(private readonly PriceFormatterInterface $priceFormatter)
    {
    }

    public function assertShownAs(float $price, string $text): void
    {
        // ...
    }
}

class FeatureContext implements Context
{
    public function __construct(private readonly PriceAssertions $priceAssertions)
    {
    }
}
```

Classes that Magento generates, like factories (`ProductFactory`) and proxies, work too.

## One instance per scenario

Within a scenario, every injection of a service gets the same instance: the context constructor, all steps and the
services that Magento creates for your code. Magento's object manager keeps one shared instance of each service, like
in the application. So a test double that one step sets up is the one your code uses in the next step (see
[Areas and test doubles](areas-and-test-doubles.md#test-doubles-in-steps)).

The next scenario gets a new object manager and new instances (see [Isolation](isolation.md)).

## Mink

With Behat's [MinkExtension](https://github.com/FriendsOfBehat/MinkExtension) enabled, Mink objects can be injected like
Magento services, into contexts, steps, transformations and the classes Magento creates (like helper classes):

- `Behat\Mink\Mink`: Behat's Mink
- `Behat\Mink\Session`: the default Mink session of the scenario. Mink picks it only after the contexts are created
  (for example for `@javascript` or `@mink:<session>` scenarios), so you get a proxy that asks Mink for the session the
  first time you use it. Don't keep the session beyond the scenario.

```php
use Behat\Mink\Session;

class ProductPage
{
    public function __construct(private readonly Session $session)
    {
    }

    public function shownPrice(): string
    {
        return $this->session->getPage()->find('css', '.product-info-main .price')?->getText() ?? '';
    }
}
```

Contexts can also implement `MinkAwareContext` or extend `RawMinkContext`, as usual.

Other objects of Behat and its extensions (classes in the `Behat\` and `FriendsOfBehat\` namespaces, like Mink drivers)
belong to Behat, so Magento's object manager doesn't create them: it would create empty ones, not the ones Behat set up.
Asking for one stops Behat with an error that says so. Plain Behat is no different: its own service container only hands
out the services you registered.

## When Magento can't create a service

Behat stops the scenario with Magento's reason, for example for an interface without a preference:

```text
Magento could not create "Acme\Shop\Service\TaxCalculatorInterface": ...
```
