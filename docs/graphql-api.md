# Testing a GraphQL API

For a headless shop, scenarios can test the GraphQL API the storefront uses: set up data with Magento's services, send
GraphQL requests over HTTP to the running Magento, and check the response (and, where it matters, the data again
through the services).

Most scenarios are still better off calling the services directly: they are faster and can use test doubles. A few
GraphQL scenarios per important flow check what only the API has: the schema, the resolvers, customer tokens, error
messages, and the DI configuration of the `graphql` area.

## A GraphQL client

Magento requires Guzzle (`guzzlehttp/guzzle`), so every Magento project has it. A small helper class in
`features/bootstrap` sends the requests; the object manager creates it, like any other helper class (see
[Helper classes](injecting-services.md#helper-classes)):

```php
namespace Acme\Test;

use GuzzleHttp\Client;
use Magento\Framework\UrlInterface;
use Magento\Store\Model\StoreManagerInterface;

class GraphQlClient
{
    public function __construct(
        private readonly Client $http,
        private readonly StoreManagerInterface $storeManager,
    ) {
    }

    /**
     * Sends a GraphQL request to a store view, with its code in GraphQL's Store header
     *
     * @param array<string, mixed> $variables
     * @return array<string, mixed> the decoded response, with its data and errors
     */
    public function query(string $storeCode, string $query, array $variables = [], ?string $customerToken = null): array
    {
        $baseUrl = $this->storeManager->getStore($storeCode)->getBaseUrl(UrlInterface::URL_TYPE_WEB, true);

        $headers = ['Store' => $storeCode];
        if ($customerToken !== null) {
            $headers['Authorization'] = 'Bearer ' . $customerToken;
        }

        $response = $this->http->post($baseUrl . 'graphql', [
            'json' => ['query' => $query, 'variables' => $variables],
            'headers' => $headers,
        ]);

        return json_decode((string) $response->getBody(), true, flags: JSON_THROW_ON_ERROR);
    }
}
```

The URL comes from Magento's configuration, so the same suite works on every environment that has a web server running
Magento:

- **The store view is always explicit.** GraphQL picks it from the `Store` header, and the URL is that store view's
  own. (Without a store code, `getStore()` falls back to the default store view of the default website, like it does
  for `bin/magento` commands: nothing in the tests chooses a store.)
- **The secure base URL** (`getBaseUrl(UrlInterface::URL_TYPE_WEB, true)`, which is `web/secure/base_url`). Without
  arguments, `getBaseUrl()` gives the unsecure link URL here, because the test process has no secure request: often an
  `http://` URL that redirects, and an HTTP client follows a redirect of a POST request with a GET, without the query.

### From a container of a local Docker environment

When the tests run in a container (like the PHP container of a local Docker environment), the store's host name often
leads nowhere: inside the container it isn't the web server. Three things make the same URL as in the browser work:

- **A network alias.** Give the container in front of Magento (the web server or proxy) the store's host name as an
  alias on the Docker network, in `docker-compose.yml`:

  ```yaml
  proxy:
    networks:
      default: # the network the tests' container is on too
        aliases:
          - magento.localhost
  ```

- **No curl for `.localhost` names.** curl, and so Guzzle's default handler, answers any name ending in `.localhost`
  with `127.0.0.1` without asking the network's DNS. PHP's own streams do ask it: create the client with Guzzle's
  `StreamHandler`.
- **The local certificate authority.** A local HTTPS certificate comes from an authority only your machine trusts:
  give its root certificate to Guzzle's `verify` option.

```php
use GuzzleHttp\Client;
use GuzzleHttp\Handler\StreamHandler;
use GuzzleHttp\HandlerStack;

$http = new Client([
    'handler' => HandlerStack::create(new StreamHandler()),
    'verify' => 'caddy-root.crt', // the root certificate of the local authority
]);
```

## A scenario

```gherkin
Background:
  Given I shop in the "en_us" store view

Scenario: A customer signs in and sees their account
  Given there is a customer "jane@example.com" with the password "Secret-123456"
  When I sign in as "jane@example.com" with the password "Secret-123456"
  Then my account shows the email "jane@example.com"
```

```php
use Acme\Test\GraphQlClient;
use Behat\Behat\Context\Context;
use Behat\Step\Given;
use Behat\Step\Then;
use Behat\Step\When;
use Magento\Customer\Api\AccountManagementInterface;
use Magento\Customer\Api\Data\CustomerInterfaceFactory;
use Magento\Store\Model\StoreManagerInterface;

class CustomerContext implements Context
{
    private string $storeCode = 'default';

    private ?string $token = null;

    public function __construct(
        private readonly GraphQlClient $graphQl,
        private readonly AccountManagementInterface $accountManagement,
        private readonly CustomerInterfaceFactory $customerFactory,
        private readonly StoreManagerInterface $storeManager,
    ) {
    }

    #[Given('I shop in the :storeCode store view')]
    public function iShopInTheStoreView(string $storeCode): void
    {
        $this->storeCode = $storeCode;
    }

    #[Given('there is a customer :email with the password :password')]
    public function thereIsACustomer(string $email, string $password): void
    {
        // customer accounts belong to a website: the one of the store view
        $store = $this->storeManager->getStore($this->storeCode);
        $customer = $this->customerFactory->create()
            ->setWebsiteId((int) $store->getWebsiteId())
            ->setStoreId((int) $store->getId())
            ->setEmail($email)
            ->setFirstname('Jane')
            ->setLastname('Doe');

        $this->accountManagement->createAccount($customer, $password);
    }

    #[When('I sign in as :email with the password :password')]
    public function iSignIn(string $email, string $password): void
    {
        $response = $this->graphQl->query(
            $this->storeCode,
            'mutation ($email: String!, $password: String!) {
                generateCustomerToken(email: $email, password: $password) { token }
            }',
            ['email' => $email, 'password' => $password]
        );

        $this->token = $response['data']['generateCustomerToken']['token']
            ?? throw new RuntimeException(json_encode($response['errors'] ?? $response));
    }

    #[Then('my account shows the email :email')]
    public function myAccountShowsTheEmail(string $email): void
    {
        $response = $this->graphQl->query($this->storeCode, '{ customer { email } }', [], $this->token);

        if (($response['data']['customer']['email'] ?? null) !== $email) {
            throw new RuntimeException(json_encode($response));
        }
    }
}
```

## What to keep in mind

- **The request runs in the web server's PHP process**, not in the test process. The suite's test DI files and test
  doubles don't apply to it. Use harmless real services there instead, like a mail catcher (for example Mailpit) and
  your payment provider's sandbox.
- **The data is real.** Steps and requests use the same database. Make the data of each scenario unique (like an email
  with a random part), or remove it after the scenario (deleting needs Magento's secure area, see
  [Deleting data, and the logged-in admin](areas-and-test-doubles.md#deleting-data-and-the-logged-in-admin)).
- **GraphQL errors come with status 200.** Check the response's `errors`, as the steps above do.
- **A remote environment** (like staging) works the same way for smoke tests, but its data isn't yours and nothing
  there can be replaced: keep those scenarios few, and in their own suite.
