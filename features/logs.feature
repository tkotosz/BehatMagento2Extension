Feature: Magento's logs
  In order to find out what went wrong
  As a developer
  I want to know where Magento's logs of the test run are

  Magento's logs of the test runs are in the extension's cache folder, not in the project's var/log.

  Background:
    Given I have a Magento module called "Acme_Shop"
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Behat\Step\When;
      use Psr\Log\LoggerInterface;

      class FeatureContext implements Context
      {
          #[When('the code under test logs an error')]
          public function theCodeUnderTestLogsAnError(LoggerInterface $logger): void
          {
              $logger->error('The warehouse is not reachable');
          }

          #[Then('it works')]
          public function itWorks(): void
          {
          }
      }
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
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """

  Scenario: Behat says where the logs are when Magento wrote to them
    Given I have the feature:
      """
      Feature: Stock

        Scenario: The warehouse is down
          When the code under test logs an error
      """
    When I run Behat
    Then it should pass with "Magento wrote to its logs during this run:"
    And I should see the message "/var/log/system.log"
    And nothing was written to the generated and var folders of the Magento project

  Scenario: Nothing about logs when Magento didn't write to them
    Given I have the feature:
      """
      Feature: Stock

        Scenario: All fine
          Then it works
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And I should not see the message "Magento wrote to its logs"

  Scenario Outline: Custom log files of modules, built on Magento's log handler
    Given the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <virtualType name="Acme\Shop\Logger\VirtualHandler" type="Magento\Framework\Logger\Handler\Base">
              <arguments>
                  <argument name="fileName" xsi:type="string">/var/log/acme_virtual.log</argument>
              </arguments>
          </virtualType>
          <virtualType name="Acme\Shop\Logger\Logger" type="Magento\Framework\Logger\Monolog">
              <arguments>
                  <argument name="name" xsi:type="string">acme</argument>
                  <argument name="handlers" xsi:type="array">
                      <item name="file" xsi:type="object"><handler></item>
                  </argument>
              </arguments>
          </virtualType>
          <type name="Acme\Shop\Service\Warehouse">
              <arguments>
                  <argument name="logger" xsi:type="object">Acme\Shop\Logger\Logger</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the class "Acme\Shop\Logger\ClassHandler":
      """
      <?php

      namespace Acme\Shop\Logger;

      use Magento\Framework\Logger\Handler\Base;

      class ClassHandler extends Base
      {
          protected $fileName = '/var/log/acme_class.log';
      }
      """
    And I have the class "Acme\Shop\Service\Warehouse":
      """
      <?php

      namespace Acme\Shop\Service;

      use Psr\Log\LoggerInterface;

      class Warehouse
      {
          public function __construct(private readonly LoggerInterface $logger)
          {
          }

          public function check(): void
          {
              $this->logger->error('The warehouse is not reachable');
          }
      }
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Service\Warehouse;
      use Behat\Behat\Context\Context;
      use Behat\Step\When;

      class FeatureContext implements Context
      {
          #[When('the warehouse is checked')]
          public function theWarehouseIsChecked(Warehouse $warehouse): void
          {
              $warehouse->check();
          }
      }
      """
    And I have the feature:
      """
      Feature: Stock

        Scenario: The warehouse is down
          When the warehouse is checked
      """
    When I run Behat
    Then it should pass with "Magento wrote to its logs during this run:"
    And I should see the message "/var/log/<file>"
    And nothing was written to the generated and var folders of the Magento project

    Examples:
      | handler                         | file             |
      | Acme\Shop\Logger\ClassHandler   | acme_class.log   |
      | Acme\Shop\Logger\VirtualHandler | acme_virtual.log |
