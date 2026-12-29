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

# Three sons that depend on each other, with leikari
house:
    blood run draculea_examples.house.main

# A son that goes on where it was cut off, with strigoi
journal:
    blood run draculea_examples.journal.main

# A crash that leikari handles, and a hang that only the father can end
crew:
    blood run draculea_examples.crew.main

# Waiting longer than `silence`, with a clock that beats
patience:
    blood run draculea_examples.patience.main

# kill -9 the father: the son must not outlive it
orphan:
    tools/orphan.sh

# The command `dracul` with real signals
signals:
    tools/dracul.sh

# Thousands of sons, and nothing may be left behind. `just soak 1200` for a long one
soak seconds="30":
    tools/soak.sh {{seconds}}

# `blood pkg add` from an empty project. Takes the last commit
adopt *args:
    tools/adopt.sh {{args}}

# Install `dracul` into ~/.local/bin
install:
    mkdir -p ~/.local/bin
    blood build dracul.main --release -o ~/.local/bin/dracul

ci: fetch check test orphan signals house journal crew patience
