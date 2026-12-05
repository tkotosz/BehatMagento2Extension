Feature: Extension attributes
  In order to test code that uses extension attributes
  As a developer
  I want Magento to generate the extension attribute classes from the modules' extension_attributes.xml

  Background:
    Given I have a Magento module called "Acme_Shop"
    And I have the interface "Acme\Shop\Api\Data\ItemInterface":
      """
      <?php

      namespace Acme\Shop\Api\Data;

      use Magento\Framework\Api\ExtensibleDataInterface;

      interface ItemInterface extends ExtensibleDataInterface
      {
          public function getExtensionAttributes(): ?ItemExtensionInterface;

          public function setExtensionAttributes(ItemExtensionInterface $extensionAttributes): void;
      }
      """
    And the "Acme_Shop" module has the file "etc/extension_attributes.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:Api/etc/extension_attributes.xsd">
          <extension_attributes for="Acme\Shop\Api\Data\ItemInterface">
              <attribute code="gift_note" type="string"/>
          </extension_attributes>
      </config>
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Api\Data\ItemExtensionFactory;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          #[Then('an item can have the gift note :note')]
          public function anItemCanHaveTheGiftNote(string $note, ItemExtensionFactory $itemExtensionFactory): void
          {
              $extension = $itemExtensionFactory->create();
              $extension->setGiftNote($note);

              if ($extension->getGiftNote() !== $note) {
                  throw new RuntimeException('The gift note is ' . $extension->getGiftNote());
              }
          }

          #[Then('an item can be gift wrapped')]
          public function anItemCanBeGiftWrapped(ItemExtensionFactory $itemExtensionFactory): void
          {
              $extension = $itemExtensionFactory->create();
              $extension->setGiftWrapped(true);

              if ($extension->getGiftWrapped() !== true) {
                  throw new RuntimeException('The item is not gift wrapped');
              }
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

  Scenario: Magento generates the extension attribute classes
    Given I have the feature:
      """
      Feature: Items

        Scenario: Gift note
          Then an item can have the gift note "Happy birthday"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And nothing was written to the generated and var folders of the Magento project

  Scenario: A new extension attribute is there on the next run
    Given I have the feature:
      """
      Feature: Items

        Scenario: Gift note
          Then an item can have the gift note "Happy birthday"
      """
    And I run Behat
    And it should pass with "1 scenario (1 passed)"
    And the "Acme_Shop" module has the file "etc/extension_attributes.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:Api/etc/extension_attributes.xsd">
          <extension_attributes for="Acme\Shop\Api\Data\ItemInterface">
              <attribute code="gift_note" type="string"/>
              <attribute code="gift_wrapped" type="bool"/>
          </extension_attributes>
      </config>
      """
    And I have the feature:
      """
      Feature: Items

        Scenario: Gift wrapping
          Then an item can be gift wrapped
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
