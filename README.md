# docker-compose-images-upgrade

## about
This is a small Icinga/Nagios plugin which will monitor images defined by a docker compose file/directory for upgrades. It works by running `docker pull` operations for the corresponding image names/tags and then checking whether the image currently running in the local container is up to date.

## prerequisites

Requires [yq](https://mikefarah.gitbook.io/yq).

## description

To prevent these `pull` operations from messing with the images currently  used by docker compose, the image actually in use for a service should be “pinned” by explicitly setting the corresponding image sha256-digest. This ensures that, even when a service is restarted, the pre-defined image is still used until the hash digest is explicitly changed in the `docker-compose.yaml`.

Also, in order to be able to specify which tag should be pulled, there should be an `image-source-tag` defined in a custom `x-upgrade-data` section like this:

```yaml
services:
  db:
    image: mariadb@sha256:628f228f0fd5913a2204386…
    x-upgrade-data:
      image-source-tag: mariadb:12
```

In this example, the latest mariadb version 12 image is being pulled and compared to the currently active image. Once the digest differs, the plugin gives a warning along with the latest digest info.