#! /bin/bash
#
# Copyright (C) 2018  University of Oregon
# 
# You may distribute under the terms of either the GNU General Public
# License or the Apache License, as specified in the LICENSE file.
# 
# For more information, see the LICENSE file.
# 
#
# set -x

userId=$(/usr/bin/id | awk 'BEGIN { FS = " " } { print $1 }')
if [ $userId != "uid=0(root)" ]; then
  s=1
  t=3
  while [[ $s = 1 ]] && [[ ! $t = 0 ]]; do
     if [ -f /etc/debian_version ]; then
	echo "If requested, please enter the admin (sudo) password"
        sudo $0 $* ;
     else
        echo "Please enter this system's root user password"
        su root -c "$0 $*";
     fi
     s=$?
     t=$((t-1))
     echo " "
  done
  if [ $t = 0 ]; then
      echo "Access denied. Type cntrl-C to exit this window."
      echo "Type $0 to start the installation program again"
      echo ""
  fi
  exit
fi

ovjRepo() {
   cat >/etc/yum.repos.d/openvnmrj.repo  <<EOF

[openvnmrj]
name=OpenVnmrJ repository
baseurl=file://$repoPath
gpgcheck=0
enabled=1
EOF
}


if [[ $# -eq 1 ]]; then
  repoPath=$1
else
  repoPath=$(dirname $(dirname $(readlink -f $0)))
  repoPath=$repoPath/openvnmrj.repo
fi

if [[ ! -d $repoPath ]]; then
  echo "OpenVnmrJ repository $repoPath does not exist"
  exit 1
fi

if [ -f /etc/debian_version ]; then
   infile="/etc/apt/sources.list"
   outfile="/etc/apt/sources.ovj"
   # A second run must not overwrite the saved sources with our own line.
   movedList=0
   if [[ ! -e $outfile ]]; then
      mv $infile $outfile
      movedList=1
   fi
#   grep "^deb" $outfile | awk '$2="file:'$repoPath'"' > $infile
   # copy:, not file:. With file:, apt reads the package index from the
   # repository as its unprivileged _apt user, which can't reach a
   # repository inside a home folder (0750 on Ubuntu 21.04 and later), so
   # apt finds no packages. copy: has apt copy the files out as root first.
   echo "deb [ trusted=yes ] copy:$repoPath /" > $infile
   # Ubuntu 24+ keeps its sources in sources.list.d (ubuntu.sources, and
   # cdrom.sources after an ISO install). Set them aside too: an installed
   # system has package lists for them, and apt would try to download
   # from them. installpkgs puts them back.
   movedDir=0
   if [[ -d /etc/apt/sources.list.d ]] && [[ ! -e /etc/apt/sources.list.d.ovj ]]; then
      mv /etc/apt/sources.list.d /etc/apt/sources.list.d.ovj
      mkdir /etc/apt/sources.list.d
      movedDir=1
   fi
   # Stop here if apt can't read the repository: load.nmr would otherwise
   # find no packages. The warnings apt prints on success are not shown.
   errfile=$(mktemp)
   if ! apt-get update 2> $errfile; then
      grep -v "Download is performed unsandboxed" $errfile
      rm -f $errfile
      if [[ $movedList -eq 1 ]]; then
         mv $outfile $infile
      fi
      if [[ $movedDir -eq 1 ]]; then
         rmdir /etc/apt/sources.list.d && \
            mv /etc/apt/sources.list.d.ovj /etc/apt/sources.list.d
      fi
      echo ""
      echo "apt could not read the OpenVnmrJ repository $repoPath"
      echo "The apt sources have been put back. Do not run load.nmr yet."
      echo "When this system is back online, run 'sudo apt-get update'."
      exit 1
   fi
   rm -f $errfile
else
   rm -f /etc/yum.repos.d/openvnmrj.repo
   if ! hash createrepo 2> /dev/null; then
      yum -y install --disablerepo="*" $repoPath/createrepo* $repoPath/drpm* > /dev/null
   fi
   createrepo $repoPath
   ovjRepo
   if hash sysytemctl 2> /dev/null; then
      systemctl stop packagekit > /dev/null 2>&1
   fi
   npids=$(ps -ef  | grep PackageKit | grep -v grep | awk '{ printf("%d ",$2) }')
   for prog_pid in $npids
   do
     kill $prog_pid
     sleep 2
   done
   yum clean all
fi
exit

