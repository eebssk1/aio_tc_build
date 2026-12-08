#!/bin/bash

CUR=$PWD

if [ -e /opt/newcc/bin ]; then
export PATH=/opt/newcc/bin:$PATH
export LD_LIBRARY_PATH=/opt/newcc/lib
fi

MLIB=1
TAC=skylake
if [ "x$1" = "xlegacy" ]; then
CFIX=_legacy
CFIX2=-legacy
TAC=sandybridge
MLIB=0
fi

if [ "x$(which ccache)" != "x" ]; then
export CC="ccache gcc" CXX="ccache g++"
fi

export PATH=$CUR/out/bin:$PATH

export CFLAGS="-U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=1 -D__BUILD_NO_CON__ -Wa,-O2 -I/usr/local/include  @$CUR/gccflags -flto-compression-level=1 -flto=2 -frandom-seed=1"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="-L/usr/local/lib @$CUR/ldflags"
export AR="gcc-ar"
export RANLIB="gcc-ranlib"
export NM="gcc-nm"

curl -L "https://github.com/eebssk1/mingw-crt-build/releases/latest/download/mingw-crt.tgz" | tar -zxf -

echo current utc time 1 is $(date -u)
TMS=$(date +%s)

cd mingw-w64-mingw-w64; mkdir build; cd build

../configure --without-headers --without-crt --with-tools=all --prefix=$CUR/out || exit 255
make -j$(($N+3)) all MAKEINFO=true || exit 255
make -j install-strip MAKEINFO=true

cd $CUR

cd m_binutils; mkdir build; cd build

if [ x$MLIB = x1 ]; then
MLPA="--enable-multilib"
else
MLPA="--disable-multilib"
fi

export LDFLAGS="$LDFLAGS -L${PWD}/libiberty"

../configure --prefix=$CUR/out --target=x86_64-w64-mingw32 --enable-64-bit-bfd --enable-nls $MLPA --disable-rpath --enable-install-libiberty --enable-plugins --enable-deterministic-archives --disable-werror --enable-lto --with-system-zlib --with-zstd --disable-gdb --disable-gdbserver --disable-gprof --disable-gprofng || exit 255
make -j$(($N+2)) all MAKEINFO=true || exit 255

make -j install-strip MAKEINFO=true
TMM=$(date +%s)

echo current utc time 2 is $(date -u)

cd $CUR

if [ "x$MS" != "x" ]; then
SUF="_ms"
fi

cp -a mingw-crt/ucrt64$CFIX2$SUF/. out/x86_64-w64-mingw32/
ln -s ./include out/x86_64-w64-mingw32/sys-include

if [ x$MLIB = x1 ]; then
echo multilib enabled ~.
MLPAR="--enable-multiarch --enable-multilib --with-arch-32=haswell --with-multilib-list=m32,m64 --with-abi=m64"
mkdir -p out/x86_64-w64-mingw32/lib/32/bin
ln -s ./lib/32 out/x86_64-w64-mingw32/lib32
cp -a mingw-crt/msvcrt32/lib/. out/x86_64-w64-mingw32/lib32/
cp -a mingw-crt/msvcrt32/bin/. out/x86_64-w64-mingw32/lib32/bin
else
MLPAR="--disable-multiarch --disable-multilib"
fi

cd m_gcc; mkdir build; cd build

export lt_cv_deplibs_check_method='pass_all'
export gcc_cv_have_tls=yes
export glibcxx_cv_atomic_word=yes
export CPPFLAGS_FOR_TARGET="-DWIN32_LEAN_AND_MEAN -DCOM_NO_WINDOWS_H @$CUR/gccflags"
export LDFLAGS_FOR_TARGET="@$CUR/ldflagsm"
export CFLAGS_FOR_TARGET="-ffunction-sections -fdata-sections -Wa,-O2 -D__BUILD_NO_CON__"
export CXXFLAGS_FOR_TARGET="$CFLAGS_FOR_TARGET"

echo current utc time 3 is $(date -u)

../configure --prefix=$CUR/out --target=x86_64-w64-mingw32 --enable-mingw-wildcard --enable-version-specific-runtime-libs --enable-checking=release --with-local-prefix=$CUR/out/x86_64-w64-mingw32/local  --with-arch=$TAC --with-tune=icelake-client --with-gcc-major-version-only --disable-cet --disable-vtable-verify --enable-tls --enable-plugin  --enable-libatomic --enable-threads=posix --enable-graphite --enable-libstdcxx-backtrace=yes --enable-fully-dynamic-string --enable-libstdcxx-filesystem-ts --enable-libstdcxx-time --disable-libstdcxx-pch --with-libstdcxx-zoneinfo="yes" --enable-lto --enable-libgomp --disable-libssp --enable-shared=libgcc,libstdc++,libgomp,libatomic $MLPAR --disable-rpath --disable-nls --disable-werror --disable-symvers --disable-libstdcxx-debug --enable-languages=c,c++,lto --disable-sjlj-exceptions --with-specs-file="$CUR/mingw64.specs" || exit 255
make -j$(($N+2)) all MAKEINFO=true || exit 255

make -j install-strip MAKEINFO=true

GCV=$(cat ../gcc/BASE-VER | cut -d'.' -f 1)

cd $CUR/out/bin

for a in cpp g++ gcc gcc-ar gcc-nm gcc-ranlib gcov
do
TA=${a}-${GCV}
TB=x86_64-w64-mingw32-${a}
if [ -e $a ] && [ ! -e ${TA} ]; then
ln -s ${a} ${TA}
fi
if [ -e ${TB} ] && [ ! -e ${TB}-${GCV} ]; then
ln -s ${TB} ${TB}-${GCV}
fi
done

echo current utc time 4 is $(date -u)
TME=$(date +%s)
TMT0=$((($TMM-$TMS)/60))
TMT1=$((($TME-$TMM)/60))
TMA=$(($TMT0+$TMT1))
echo "part 1 took $TMT0 min, part 2 took $TMT1 min, which sum to $TMA min together!"

cd $CUR

if [ $MLIB = 1 ]; then
echo "Copy multi-arch compability wrapper !"
pushd out/bin
cp -dr $CUR/mingw-32-wrapper/* ./
for a in cpp g++ gcc gcc-ar gcc-nm gcc-ranlib gcov
do
TB=i686-w64-mingw32-$a
if [ -e ${TB} ] && [ ! -e ${TB}-${GCV} ]; then
ln -s ${TB} ${TB}-${GCV}
fi
done
popd
fi

rm -rf out/x86_64-w64-mingw32/sys-include

mv out x86_64-w64$CFIX-mingw32$SUF
tar -I 'bzip2 -9' -cf x86_64-w64$CFIX-mingw32-cross$SUF.tb2 x86_64-w64$CFIX-mingw32$SUF
ln -s x86_64-w64$CFIX-mingw32$SUF out || exit 0
