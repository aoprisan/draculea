export PATH := env_var('HOME') + "/.blood/bin:" + env_var('PATH')

default: ci

# Install the pinned compiler
setup:
    curl -fsSLo /tmp/blood-install.sh https://raw.githubusercontent.com/anomalyco/blood/v0.0.25/tools/install/install.sh
    sh /tmp/blood-install.sh --version 0.0.25

fetch:
    blood pkg fetch

check:
    blood check --all-errors

test *args:
    blood test {{args}}

lint:
    blood lint

# A son that crashes, hangs, and finally does its work
demo:
    blood run draculea_examples.throne.main

# kill -9 the father: the son must not outlive it
orphan:
    tools/orphan.sh

ci: fetch check test orphan
