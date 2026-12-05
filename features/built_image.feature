Feature: Testing a built project, like a Docker image
  In order to test the same code I deploy
  As a developer
  I want to run Behat on a project that has compiled DI and a read-only generated folder

  The compiled project of the tests (build/magento-compiled, see tests/install-magento) runs in production mode with
  all caches on and a read-only generated folder. Only classes that had plugins at build time have interceptors. Its compiled DI is out of date on purpose: it was compiled with a
  preference for CompiledGreeter and a plugin that adds "!", then the di.xml was changed to XmlGreeter and no plugin.

  Background:
    Given Behat runs with the compiled Magento project
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Fixture\BuiltImage\Service\Greeting;

      class FeatureContext implements Context
      {
          #[Then('a parcel can have the tracking number :number')]
          public function aParcelCanHaveTheTrackingNumber(
              string $number,
              \Fixture\BuiltImage\Api\Data\ParcelExtensionFactory $parcelExtensionFactory
          ): void {
              $extension = $parcelExtensionFactory->create();
              $extension->setTrackingNumber($number);

              if ($extension->getTrackingNumber() !== $number) {
                  throw new RuntimeException('The tracking number is ' . $extension->getTrackingNumber());
              }
          }

          #[Then('the greeting is :text')]
          public function theGreetingIs(string $text, Greeting $greeting): void
          {
              if ($greeting->text() !== $text) {
                  throw new RuntimeException('The greeting is ' . $greeting->text());
              }
          }
      }
      """

  Scenario: The di.xml files decide, not the compiled DI
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "xml"
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => '%compiled_magento_project%/app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the compiled Magento project is unchanged

  Scenario: The suite's DI files work without being compiled
    Given I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Fixture\BuiltImage\Service\GreeterInterface" type="Fixture\BuiltImage\Fake\FakeGreeter"/>
      </config>
      """
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "fake"
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => '%compiled_magento_project%/app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => ['area' => 'frontend', 'di' => ['features/bootstrap/di/test.xml']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the compiled Magento project is unchanged

  Scenario: A plugin of the tests on a class without an interceptor
    Given I have the test class "Acme\Test\QuestionPlugin":
      """
      <?php

      namespace Acme\Test;

      use Fixture\BuiltImage\Service\XmlGreeter;

      class QuestionPlugin
      {
          public function afterGreet(XmlGreeter $subject, string $result): string
          {
              return $result . '?';
          }
      }
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Fixture\BuiltImage\Service\XmlGreeter">
              <plugin name="acme_question" type="Acme\Test\QuestionPlugin"/>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "xml?"
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => '%compiled_magento_project%/app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => ['di' => ['features/bootstrap/di/test.xml']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the compiled Magento project is unchanged

  Scenario: Extension attribute classes from the build
    Given I have the feature:
      """
      Feature: Parcels

        Scenario: Tracking number
          Then a parcel can have the tracking number "TRACK-1"
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => '%compiled_magento_project%/app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the compiled Magento project is unchanged
