# Areas and test doubles

## Areas

Magento's DI configuration has a global part (`etc/di.xml`) and a part for each area (`etc/frontend/di.xml`,
`etc/adminhtml/di.xml`, ...). By default a suite runs in the `global` area. To test code as it runs in another area,
set the suite's area:

```php
'magento' => ['area' => 'frontend'],
```

The area's di.xml files then apply on top of the global ones, and Magento's application state reports that area. The
area has to exist in your project (`global`, `frontend`, `adminhtml`, `crontab`, `webapi_rest`, ...).

### No area, like `bin/magento`

The default `global` area is what Magento's own integration tests use. `bin/magento` is different: it sets no area
code at all, and commands that need one set it themselves. Code that does that, like a command's `execute()` called
from a step, fails in a suite with an area: Magento allows setting the area code only once, and throws
`Area code is already set`.

For such code, run the suite without an area:

```php
'magento' => ['area' => 'none'],
```

The DI configuration is then the global one, as under `bin/magento`, and the code under test sets the area code
itself. Override areas work the same way.

## Override areas

An override area is a folder of di.xml files that a suite applies on top of its area. Use one to replace services
with test doubles: a fake for an external API, an in-memory repository instead of the database, a fixed clock.

```xml
<!-- app/code/Acme/Stock/etc/test/di.xml -->
<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
    <preference for="Acme\Stock\Api\StockSourceInterface" type="Acme\Stock\Test\FakeStockSource"/>
</config>
```

```php
'magento' => ['override_areas' => ['test']],
```

How it works:

- The extension reads `etc/<name>/di.xml` of every enabled module and applies it after the area's configuration.
- It isn't a real Magento area: Magento itself never reads these files, and the name doesn't need registering anywhere.
  Your application is never affected by them.
- Everything di.xml supports works: preferences, constructor arguments, virtual types, and plugins (adding a plugin,
  also to a class that has none, or disabling one with `disabled="true"`).
- The files are read every time Behat starts, never from Magento's cache, so changes apply on the next run.
- An override area that no enabled module has a di.xml for stops Behat with an error, to catch typos.

### Replacing a constructor argument

To replace a dependency of one class only, and keep the rest of its configuration:

```xml
<type name="Acme\Stock\Model\StockIndicator">
    <arguments>
        <argument name="stockSource" xsi:type="object">Acme\Stock\Test\FakeStockSource</argument>
    </arguments>
</type>
```

### Several override areas

With several override areas, they apply in the listed order, so a later one can change what an earlier one set. This
lets suites share replacements and add their own. For example, every suite replaces the external stock API (`test`), and
the application suite also swaps the repositories for in-memory ones (`test_in_memory`), while the integration suite
keeps the database:

```php
->withSuite(new Suite('application', [
    // ...
    'magento' => ['override_areas' => ['test', 'test_in_memory']],
]))
->withSuite(new Suite('integration', [
    // ...
    'magento' => ['override_areas' => ['test']],
]))
```

### On top of another area

Override areas work with any area:

```php
'magento' => ['area' => 'adminhtml', 'override_areas' => ['test']],
```

## Test doubles in steps

Within a scenario, a service has one instance. Your steps can take the test double and set it up, and the code under
test uses that same instance:

```php
class FakeStockSource implements StockSourceInterface
{
    /** @var array<string, int> */
    private array $quantities = [];

    public function setQuantity(string $sku, int $quantity): void
    {
        $this->quantities[$sku] = $quantity;
    }

    public function quantity(string $sku): int
    {
        return $this->quantities[$sku] ?? 0;
    }
}
```

```php
class FeatureContext implements Context
{
    public function __construct(private readonly StockIndicator $stockIndicator)
    {
    }

    #[Given('the warehouse has :quantity of :sku')]
    public function theWarehouseHas(int $quantity, string $sku, FakeStockSource $stockSource): void
    {
        $stockSource->setQuantity($sku, $quantity);
    }

    #[Then('the stock indicator of :sku is :indicator')]
    public function theStockIndicatorIs(string $sku, string $indicator): void
    {
        Assert::assertSame($indicator, $this->stockIndicator->indicator($sku));
    }
}
```

`StockIndicator` asks for `StockSourceInterface`, and with the preference above gets the same `FakeStockSource` the step
set up. The next scenario starts with an empty one.

## Where to put test doubles

Test doubles are ordinary classes of your module, for example in a `Test` or `Fake` folder. When you run the tests on a
built project with a read-only `generated` folder, keep doubles that need generated classes (factories, proxies,
plugins) out of folders named `Test`: see [Built projects and CI](built-projects.md).
