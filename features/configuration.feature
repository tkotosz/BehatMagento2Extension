Feature: Configuring the extension
  In order to use the extension in my project
  As a developer
  I want clear errors when the configuration is wrong

  Background:
    Given I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then it works
      """
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Magento\Framework\App\State;

      class FeatureContext implements Context
      {
          #[Then('it works')]
          public function itWorks(): void
          {
          }

          #[Then('Magento runs in the :area area')]
          public function magentoRunsInTheArea(string $area, State $state): void
          {
              if ($state->getAreaCode() !== $area) {
                  throw new RuntimeException('Magento runs in the ' . $state->getAreaCode() . ' area');
              }
          }
      }
      """

  Scenario: The bootstrap file is in a different place
    Given I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then Magento runs in the "global" area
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
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => '%paths.base%/app/../app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'services' => '@bex_magento2.service_container',
                  'autowire' => true,
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: The bootstrap file does not exist
    Given I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => 'magento/app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'services' => '@bex_magento2.service_container',
              ]))
      );
      """
    When I run Behat
    Then it should fail with "Magento's bootstrap file was not found at"
    And I should see the message "magento/app/bootstrap.php. Set its path in the bootstrap option of the extension."

  Scenario: A suite that does not use Magento doesn't start it
    Given I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => 'no/magento/here.php']))
              ->withSuite((new Suite('default'))->withContexts('FeatureContext'))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: A suite with Magento settings that does not use Magento's services
    Given I have the configuration:
      """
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
                  'contexts' => ['FeatureContext'],
                  'magento' => ['area' => 'frontend'],
              ]))
      );
      """
    When I run Behat
    Then it should fail with 'The "default" suite has a "magento" setting, but does not use Magento: set its "services" setting to "@bex_magento2.service_container".'

  Scenario Outline: Invalid Magento settings
    Given I have the configuration:
      """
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
                  'contexts' => ['FeatureContext'],
                  'services' => '@bex_magento2.service_container',
                  'magento' => <settings>,
              ]))
      );
      """
    When I run Behat
    Then it should fail with 'Invalid "magento" setting in the "default" suite: '
    And I should see the message "<problem>."

    Examples:
      | settings                       | problem                                                                       |
      | 'frontend'                     | it must be an array, like ['area' => 'frontend', 'override_areas' => ['test']] |
      | ['areas' => ['frontend']]      | unknown keys areas (allowed: area, override_areas)                            |
      | ['area' => '']                 | area must be the code of a Magento area, like global, frontend or adminhtml   |
      | ['override_areas' => 'test']   | override_areas must be a list of area names, like ['test']                    |
      | ['override_areas' => [['x']]]  | override_areas must only contain area names, like 'test'                      |
