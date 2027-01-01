=========================================
Spilo: HA PostgreSQL Clusters with Docker
=========================================

Spilo is a Docker image that provides PostgreSQL and `Patroni <https://github.com/zalando/patroni>`__ bundled together. Patroni is a template for PostgreSQL HA. Multiple Spilos can create a resilient High Available PostgreSQL cluster. For this, you'll need to start all participating Spilos with identical `etcd <https://github.com/coreos/etcd>`__ addresses and cluster names. 

Spilo's name derives from სპილო [spiːlɒ], the Georgian word for "elephant."  

Real-World Usage and Plans
--------------------------

Spilo is currently evolving: Its creators are working on a Postgres operator that would make it simpler to deploy scalable Postgres clusters in a Kubernetes environment, and also do maintenance tasks. Spilo would serve as an essential building block for this. There is already a `Helm chart <https://github.com/kubernetes/charts/tree/master/incubator/patroni>`__ that relies on Spilo and Patroni to provision a five-node PostgreSQL HA cluster in a Kubernetes+Google Compute Engine environment. (The Helm chart deploys Spilo Docker images, not just "bare" Patroni.)

How to Use This Docker Image
============================

.. important::
   We encourage users to build the Docker images themselves from source code using the latest tags to benefit from ongoing improvements and fixes. The team continues to maintain the project and address issues, but does not make regular releases nor publishes latest Docker images.

Spilo's setup assumes that you've correctly configured a load balancer (HAProxy, ELB, Google load balancer) that directs client connections to the master. There are two ways to achieve this: A) if the load balancer relies on the status code to distinguish between the healthy and failed nodes (like ELB), then one needs to configure it to poll the API URL; otherwise, B) you can use callback scripts to change the load balancer configuration dynamically.

**Available container registry and image architectures**

Spilo images are made available in the GitHub container registry (ghcr.io). Images are build and published as linux/amd64 and linux/arm64 on tag. For PostgreSQL version 14 currently availble images can be found here: https://github.com/zalando/spilo/pkgs/container/spilo-14


How to Build This Docker Image
==============================

    $ cd postgres-appliance

    $ docker build --tag $YOUR_TAG .


There are a few build arguments defined in the Dockerfile and it is possible to change them by specifying ``--build-arg`` arguments:

- WITH_PERL=false # set to true if you want to install perl and plperl packages into image
- PGVERSION="18" # target PostgreSQL major version
- PGOLDVERSIONS="" # empty by default; only explicitly listed additional majors are installed
- POSTGRESQL_VERSIONS="" # optional exact major.minor pins for selected majors; empty uses available repository versions
- DEMO=false # set to true to build the smallest possible image which will work only on Kubernetes
- TIMESCALEDB_APACHE_ONLY=true # set to false to build timescaledb community version (Timescale License)
- TIMESCALEDB_TOOLKIT=true # set to false to skip installing toolkit with timescaledb community edition. Only relevant when TIMESCALEDB_APACHE_ONLY=false
- ADDITIONAL_LOCALES= # additional UTF-8 locales to build into image (example: "de_DE pl_PL fr_FR")

From the repository root, build a single-major image with an explicit minor release::

    docker build postgres-appliance --tag spilo:18.6 \
      --build-arg PGVERSION=18 --build-arg PGOLDVERSIONS= \
      --build-arg POSTGRESQL_VERSIONS=18.6 --build-arg ADDITIONAL_LOCALES=zh_CN

GitHub Actions workflows are manual-only. Use ``Test Image`` for standalone
validation and ``RELEASE-IMAGE`` for native multi-platform validation and
publication to Docker Hub and Alibaba Cloud Registry. Pushes, pull requests,
GitHub releases and schedules do not trigger these workflows. GHCR publication
and the upstream Kubernetes example installation workflow are not maintained.
GitHub CodeQL default setup must remain disabled in repository settings because
it can create automatic scans independently of the workflow files.

The ``RELEASE-IMAGE`` workflow requires ``pg_version`` (for example ``18``) and
``pg_minor_version`` (for example ``18.6``). Both the test build and the published
build use this exact pin, with ``PGOLDVERSIONS`` empty. The pin controls package
selection, not which majors are installed. Invalid, mismatched or duplicate pins
fail before package installation; unavailable releases fail the build. Direct
Docker builds can omit the pin, but release workflow builds cannot.

For PostgreSQL 17.6, use the dedicated recipe selected by the release workflow.
It uses the pinned Spilo 17.11 base with the PGDG 17.6 server, client and
procedural languages and the TimescaleDB OSS 2.25.1 build for 17.6. This
single-major image includes the additional locale ``zh_CN`` only::

    docker build -f postgres-appliance/Dockerfile.17.6 -t spilo:17.6 postgres-appliance

pgvector is installed from the configured package repositories without a version
pin. Its version can change between builds; extension tests report the installed
version and check indexing and the packaged upgrade path.

Non-DEMO builds include pg_textsearch 1.3.1 for PostgreSQL 17 and 18. Set
``ENABLE_PG_TEXTSEARCH=true`` to enable it in Spilo's generated configuration.
With an explicit ``shared_preload_libraries`` setting (including KubeBlocks
parameter configuration), append ``pg_textsearch`` to the existing list and
restart PostgreSQL. Then run ``CREATE EXTENSION pg_textsearch;`` as a superuser
in each target database. PostgreSQL 14–16 do not include this extension.

Run the image locally after build:

    $ docker run -it your-spilo-image:$YOUR_TAG

Have a look inside the container:

    $ docker exec -it $CONTAINER_NAME bash

Connecting to PostgreSQL
------------------------
**Administrative Connections**

PostgreSQL is configured by default to listen to port 5432. Spilo master initializes PostgreSQL and creates the superuser and replication user (``postgres`` and ``standby`` by default).

You'll need to setup Spilo to create a database and roles for your application(s). For example:

.. code-block:: bash

    psql -h myfirstspilo.example.com -p 5432 -U admin -d postgres

**Application Connections**

Once you have created a database and roles for your application, you can connect to Spilo just like you want to connect to any other PostgreSQL cluster:

.. code-block:: bash

    psql -h myfirstspilo.example.com -p 5432 -U wow_app -d wow
    psql -d "postgresql://myfirstspilo.example.com:5432/wow?user=wow_app"

Configuration
-------------

Spilo is configured via environment variables, the values of which are either supplied manually via the environment (whenever Spilo is launched as a set of Docker containers) or added in the configuration file or manifest (whenever Spilo is used in the Docker orchestration environment, such as Kubernetes or Docker Compose).

Please go `here <https://github.com/zalando/spilo/blob/master/ENVIRONMENT.rst>`__ to see our list of environment variables.

To supply env variables manually via the environment for local testing:

    docker run -it -e YOUR_ENV_VAR=test your-spilo-image:latest

Issues and Contributing
-----------------------

Spilo welcomes questions via our `issues tracker <https://github.com/zalando/spilo/issues>`__. We also greatly appreciate fixes, feature requests, and updates; before submitting a pull request, please visit our `contributor guidelines <https://github.com/zalando/spilo/blob/master/CONTRIBUTING.rst>`__.

License
-------

This project uses the `Apache 2.0 license <https://github.com/zalando/spilo/blob/master/LICENSE>`__. 
