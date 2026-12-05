# Isolation

After every scenario, and every example of a scenario outline, the extension builds a new object manager for the next
one. So every scenario starts without any service instances: services and test doubles don't keep state from the
scenario before.

- Building an object manager is quick: the DI configuration of the suite is read once, when the suite starts, and every
  scenario's object manager is built from it.
- Memory stays flat, however many scenarios run: nothing keeps the old object managers alive.
- Within one scenario, every injection of a service gets the same instance (see [Injecting services](injecting-services.md#one-instance-per-scenario)).

What is not reset:

- **The database.** When your scenarios write to it, your contexts have to clean up. Resetting the data at the start
  of each scenario, in a `#[BeforeScenario]` hook, is the safer choice: it also removes leftovers of a run that was
  interrupted or crashed (when `#[AfterScenario]` hooks don't run), and after a failure the data stays there to
  look at. Suites that replace the repositories with in-memory ones (see
  [Areas and test doubles](areas-and-test-doubles.md)) don't need a database at all.
- **Static properties.** A class that keeps state in a static property keeps it across scenarios. Magento's own classes
  hardly do that.
- **Files**, like uploads in `pub/media`. Magento's caches are kept too, in the extension's cache folder (see
  [Built projects and CI](built-projects.md#caches)): they only hold configuration, not state.
