Feature: Testing a built project, like a Docker image
  In order to test the same code I deploy
  As a developer
  I want to run Behat on a project that has compiled DI and a read-only generated folder

  The compiled project of the tests (build/magento-compiled, see tests/install-magento) runs in production mode with
  all caches on and a read-only generated folder. Its compiled DI is out of date on purpose: it was compiled with a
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
                  'services' => '@bex_magento2.service_container',
                  'autowire' => true,
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the generated files of the compiled Magento project are unchanged

  Scenario: Override areas work without being compiled or registered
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
                  'services' => '@bex_magento2.service_container',
                  'autowire' => true,
                  'magento' => ['area' => 'frontend', 'override_areas' => ['test']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the generated files of the compiled Magento project are unchanged
