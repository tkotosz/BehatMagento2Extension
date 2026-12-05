<?php

use Behat\Config\Config;
use Behat\Config\Filter\TagFilter;
use Behat\Config\Profile;
use Behat\Config\Suite;

$suite = (new Suite('default'))->withContexts(FeatureContext::class);

// The @mink scenarios need Mink in build/magento, which tests/install-magento can't install with every Magento version
if (!is_dir(__DIR__ . '/build/magento/vendor/friends-of-behat/mink-extension')) {
    $suite->withFilter(new TagFilter('~@mink'));
}

return (new Config())
    ->withProfile(
        (new Profile('default'))
            ->withSuite($suite)
    );
