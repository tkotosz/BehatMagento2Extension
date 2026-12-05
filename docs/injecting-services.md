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

## Services of Behat and its extensions

The services of Behat and its extensions (like Mink) can be injected too, into contexts, steps, transformations and the
classes Magento creates (like helper classes). The extension looks in Behat's container first, then asks Magento:

- **By class:** an argument whose class is the class of a Behat service gets that service. When several services have
  that class, Behat stops and asks you to pick one by its id.
- **By id:** list it with an `@` in front, like `->addContext(FeatureContext::class, ['@mink'])`.
- **By interface:** for an argument typed with an interface, add a preference from the interface to the service's
  class in the suite's DI file.

```php
use Behat\Mink\Mink;

class FeatureContext implements Context
{
    public function __construct(private readonly Mink $mink, private readonly ProductRepositoryInterface $products)
    {
    }
}
```

Other classes of Behat and its extensions (in the `Behat\` and `FriendsOfBehat\` namespaces) that aren't services, like
Mink drivers, belong to Behat: Magento's object manager doesn't create them, and Behat stops with an error that says so.

### Mink's session

With Behat's [MinkExtension](https://github.com/FriendsOfBehat/MinkExtension), `Behat\Mink\Session` can be injected
too: the default Mink session of the scenario. Mink picks it only after the contexts are created (for example for
`@javascript` or `@mink:<session>` scenarios), so you get a proxy that asks Mink for the session the first time you use
it. Don't keep the session beyond the scenario.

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

### Mink's parameters

With Behat's MinkExtension, `Bex\Behat\Magento2Extension\Mink\MinkParameters` is a Behat service too: the
configuration of the MinkExtension (`base_url`, the sessions, ...), read-only, like an array:
`$minkParameters['base_url']`.

## Page objects

The page objects of [friends-of-behat/page-object-extension](https://github.com/FriendsOfBehat/PageObjectExtension)
(`Page`, `Element`) work with Mink's session and parameters from above. Their constructor is
`__construct(Session $session, array|\ArrayAccess $minkParameters = [])`. The session is a class, so Magento fills it in.
The Mink parameters aren't a single class, so Magento can't, and they need wiring once, in one of two ways.

**In the suite's DI file**, like Sylius wires its pages in Symfony's configuration. `init_parameter` is the type
Magento's DI has for arguments without a class; the extension gives Magento the Mink parameters under this name:

```xml
<type name="FriendsOfBehat\PageObjectExtension\Page\Page">
    <arguments>
        <argument name="minkParameters" xsi:type="init_parameter">Bex\Behat\Magento2Extension\Mink\MinkParameters::INIT_PARAMETER</argument>
    </arguments>
</type>
<type name="FriendsOfBehat\PageObjectExtension\Element\Element">
    <arguments>
        <argument name="minkParameters" xsi:type="init_parameter">Bex\Behat\Magento2Extension\Mink\MinkParameters::INIT_PARAMETER</argument>
    </arguments>
</type>
```

Magento passes a class's arguments down to its subclasses, so this covers all your pages and elements.

**Or with a base class** whose constructor names the classes, in plain PHP:

```php
use Behat\Mink\Session;
use Bex\Behat\Magento2Extension\Mink\MinkParameters;
use FriendsOfBehat\PageObjectExtension\Page\Page;

abstract class ShopPage extends Page
{
    public function __construct(Session $session, MinkParameters $minkParameters)
    {
        parent::__construct($session, $minkParameters);
    }
}
```

The same for `Element`, and your pages extend it (`class ProductPage extends ShopPage`).

Either way, pages and elements can be injected like any other class, into contexts, steps and other classes, and they
can take Magento services in their constructor too.

## When Magento can't create a service

Behat stops the scenario with Magento's reason, for example for an interface without a preference:

```text
Magento could not create "Acme\Shop\Service\TaxCalculatorInterface": ...
```
