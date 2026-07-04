#!/bin/bash

# 2026-07-03 - christoph.ender@it-sys-ce.de - Version 1.0, requires "yq".


if [[ $# -ne 1 && $# -ne 4 ]]
then
  echo "Syntax:"
  echo "  ${0} <compose-dir>"
  echo "  ${0} <compose-dir> <registry> <registry-username> <registry-password>"
  exit 1
fi

if [[ $# -eq 4 ]]
then
  REGISTRY=${2}
  REGISTRY_USERNAME=${3}
  REGISTRY_PASSWORD=${4}

  docker login \
   -u ${REGISTRY_USERNAME} \
   -p ${REGISTRY_PASSWORD} \
   ${REGISTRY} >/dev/null 2>&1
fi

COMPOSE_DIR=${1}

CONTAINERS=$(docker compose \
  --project-directory "${COMPOSE_DIR}" ps --format "{{.Service}}\t{{.Name}}")

IMAGE_LIST=
NEW_IMAGE_LIST=
UPDATE_FOUND=0

while read -r CONTAINER_LINE
do
  IFS=$'\t' read -r SERVICE_NAME CONTAINER_NAME <<< "${CONTAINER_LINE}"

  # Parse image name
  IMAGE=$(docker inspect "${CONTAINER_NAME}" \
    --format "{{.Config.Image}}" | sed 's/:[^:]*$//' | sed 's/@[^@]*$//')

  IMAGE_SOURCE_TAG=$(docker compose --project-directory "${COMPOSE_DIR}" config \
    | yq -r .\"services\".\"${SERVICE_NAME}\".\"x-upgrade-data\".\"image-source-tag\")

  # Get hash of currently running container image.
  RUNNING_HASH=$(docker inspect "${CONTAINER_NAME}" --format "{{.Image}}")
  RUNNING_DIGEST=$(docker image inspect --format '{{index .RepoDigests 0}}' ${RUNNING_HASH})

  # Update docker images with latest image.
  docker pull "${IMAGE_SOURCE_TAG}" --quiet >/dev/null 2>&1

  # Get hash of latest image.
  LATEST_HASH=$(docker images --no-trunc --quiet ${IMAGE_SOURCE_TAG})
  LATEST_DIGEST=$(docker image inspect --format '{{index .RepoDigests 0}}' ${LATEST_HASH})

  # Check if currently running image is not the latest.
  if [[ ${RUNNING_HASH} != ${LATEST_HASH} ]]
  then
    UPDATE_FOUND=1
    # Append to "new image" list.
    NEW_IMAGE_LIST="${NEW_IMAGE_LIST:+$NEW_IMAGE_LIST$'\n'}${IMAGE_SOURCE_TAG} - ${LATEST_DIGEST}"
  else
    # Append to "current image" list.
    IMAGE_LIST="${IMAGE_LIST:+$IMAGE_LIST$'\n'}${IMAGE_SOURCE_TAG} - ${LATEST_DIGEST}"
  fi
done <<<${CONTAINERS}



if [[ ${UPDATE_FOUND} -eq 0 ]]
then
  echo -e "OK - Using latest images in ${COMPOSE_DIR}.\n${IMAGE_LIST}"
  exit 0
else
  if [[ -n $IMAGE_LIST ]]
  then
    OUTPUT="\nUp to date images:\n${IMAGE_LIST}"
  fi

  OUTPUT="${OUTPUT}\nNew images avilable:\n${NEW_IMAGE_LIST}"

  echo -e "WARNING - New image(s) available for ${COMPOSE_DIR}.${OUTPUT}"
  exit 1
fi

