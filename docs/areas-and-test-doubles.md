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
itself. The suite's DI files (below) work the same way.

### Deleting data, and the logged-in admin

Two things Magento's code checks that a test may need to set up itself, in a `#[BeforeScenario]` hook (every scenario
starts with a fresh object manager, so the hook sets them up again for each one):

- **`isSecureArea`**: outside the admin area, Magento only deletes protected models (products, categories, customers,
  orders, stores, websites, reviews, ...) when this flag is in its registry. Without it, `delete()` fails with "Delete
  operation is forbidden for current area". That's often needed when tests clean up their data. In the `adminhtml`,
  `webapi_rest` and `webapi_soap` areas Magento allows these deletes anyway.
- **The logged-in admin user**: code that reads the current admin from the backend session (like ACL checks) needs a
  user there. Load a real one, so it has its real role and permissions. This needs the database.

```php
use Behat\Behat\Context\Context;
use Behat\Hook\BeforeScenario;
use Magento\Backend\Model\Auth\Session as AdminSession;
use Magento\Framework\Registry;
use Magento\User\Model\UserFactory;

class AdminContext implements Context
{
    public function __construct(
        private readonly Registry $registry,
        private readonly AdminSession $adminSession,
        private readonly UserFactory $userFactory,
    ) {
    }

    #[BeforeScenario]
    public function allowDeleting(): void
    {
        $this->registry->register('isSecureArea', true);
    }

    #[BeforeScenario]
    public function logInTheAdmin(): void
    {
        $this->adminSession->setUser($this->userFactory->create()->loadByUsername('test-admin'));
    }
}
```

## Replacing services with test doubles

A suite can list di.xml files of its own, which apply on top of its area. Use them to replace services with test
doubles: a fake for an external API, an in-memory repository instead of the database, a fixed clock. They belong to the
tests, so keep them next to the tests, not in your modules:

```xml
<!-- features/bootstrap/di/test.xml -->
<?xml version="1.0"?>
<config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
    <preference for="Acme\Stock\Api\StockSourceInterface" type="Acme\Stock\Test\FakeStockSource"/>
</config>
```

```php
'magento' => ['di' => ['features/bootstrap/di/test.xml']],
```

How it works:

- The files use Magento's di.xml format, and Magento's schema validates them.
- Paths are relative to the folder of the Behat configuration.
- The extension applies them after the area's configuration. Magento itself never reads them, so your application is
  never affected by them.
- Everything di.xml supports works: preferences, constructor arguments, virtual types, and plugins (adding a plugin,
  also to a class that has none, or disabling one with `disabled="true"`).
- The files are read every time Behat starts, never from Magento's cache, so changes apply on the next run.
- A file that doesn't exist stops Behat with an error.

### Replacing a constructor argument

To replace a dependency of one class only, and keep the rest of its configuration:

```xml
<type name="Acme\Stock\Model\StockIndicator">
    <arguments>
        <argument name="stockSource" xsi:type="object">Acme\Stock\Test\FakeStockSource</argument>
    </arguments>
</type>
```

### Several DI files

Several files apply in the listed order, so a later one can change what an earlier one set. This lets suites share
replacements and add their own. For example, every suite replaces the external stock API (`test.xml`), and the
application suite also swaps the repositories for in-memory ones (`in-memory.xml`), while the integration suite keeps
the database:

```php
->withSuite(new Suite('application', [
    // ...
    'magento' => ['di' => ['features/bootstrap/di/test.xml', 'features/bootstrap/di/in-memory.xml']],
]))
->withSuite(new Suite('integration', [
    // ...
    'magento' => ['di' => ['features/bootstrap/di/test.xml']],
]))
```

### On top of another area

The DI files work with any area:

```php
'magento' => ['area' => 'adminhtml', 'di' => ['features/bootstrap/di/test.xml']],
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

Next to the tests: Behat autoloads the classes in `features/bootstrap`, and namespaced classes work too (for example
`features/bootstrap/Acme/Stock/Test/FakeStockSource.php` for `Acme\Stock\Test\FakeStockSource`). Magento's object
manager creates them like any other class.

Classes Magento generates for test doubles, like a factory or an interceptor, are written to the extension's work
folder, never into your project (see [Generated classes and caches stay out of the project](built-projects.md#generated-classes-and-caches-stay-out-of-the-project)).
