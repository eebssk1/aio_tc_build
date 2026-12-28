#!/bin/sh

CUR=$PWD

if [ -e /opt/newcc/bin ]; then
export PATH=/opt/newcc/bin:$PATH
export LD_LIBRARY_PATH=/opt/newcc/lib
fi

case "$1" in
32)
BIT=32
TARGET=arm-linux-gnueabihf
ADDI="--with-arch=armv7-a --with-fpu=neon --with-float=hard"
;;
64)
BIT=64
TARGET=aarch64-linux-gnu
ADDI="--with-arch=armv8.2-a --with-tune=cortex-a76.cortex-a55"
;;
*)
echo "No target !"
exit 255
;;
esac

if [ "x$(which ccache)" != "x" ]; then
export CC="ccache gcc" CXX="ccache g++"
fi

export PATH=$CUR/out/bin:$PATH

export CFLAGS="-U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=1 -D__BUILD_NO_CON__ -I/usr/local/include  @$CUR/gccflags -flto-compression-level=1 -flto=2 -frandom-seed=1"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="-L/usr/local/lib @$CUR/ldflags"
export AR="gcc-ar"
export RANLIB="gcc-ranlib"
export NM="gcc-nm"

echo current utc time 1 is $(date -u)
TMS=$(date +%s)

cd m_binutils; mkdir build; cd build

../configure --prefix=$CUR/out --target=$TARGET $ADDI --with-sysroot=$CUR/out/$TARGET --enable-64-bit-bfd --enable-nls --disable-rpath --disable-multilib --enable-install-libiberty --enable-threads=posix --enable-plugins --enable-deterministic-archives --disable-werror --enable-lto --with-system-zlib --with-zstd --disable-gdb --disable-gdbserver --disable-gprof --disable-gprofng || exit 255
make -j$(($N+2)) all MAKEINFO=true || exit 255

make -j install-strip MAKEINFO=true

echo current utc time 2 is $(date -u)
TMM=$(date +%s)

cd $CUR

apt-get install -y gcc-$TARGET || exit 128

cp -r /usr/$TARGET $CUR/tmp
rm -rf $CUR/tmp/bin
cp -r $CUR/tmp/* $CUR/out/$TARGET/
rm -rf $CUR/tmp/
mkdir -p $CUR/out/$TARGET/usr/$TARGET
ln -s ../../lib $CUR/out/$TARGET/usr/$TARGET/lib
ln -s ../../include $CUR/out/$TARGET/usr/$TARGET/include

cd m_gcc; mkdir build; cd build

export CFLAGS_FOR_TARGET="@$CUR/gccflagsa -D__BUILD_NO_CON__ -ffunction-sections -fdata-sections"
export CXXFLAGS_FOR_TARGET="-fdeclone-ctor-dtor $CFLAGS_FOR_TARGET"
export LDFLAGS_FOR_TARGET="@$CUR/ldflagsa"

echo current utc time 3 is $(date -u)

../configure --prefix=$CUR/out --target=$TARGET $ADDI --with-sysroot=$CUR/out/$TARGET --enable-checking=release --disable-fixincludes --enable-libatomic --enable-threads --enable-graphite --enable-fully-dynamic-string --enable-libstdcxx-filesystem-ts --enable-libstdcxx-time --enable-lto --enable-plugin --enable-libgomp --disable-libssp --disable-multilib --disable-rpath --enable-nls --disable-werror --disable-symvers --with-gcc-major-version-only --enable-linker-build-id --disable-vtable-verify --enable-default-pie  --with-default-libstdcxx-abi=new  --disable-libstdcxx-debug --disable-libsanitizer --with-linker-hash-style=gnu --enable-languages=c,c++,lto --with-specs-file="$CUR/arm.specs" || exit 255
make -j$(($N+2)) all MAKEINFO=true || exit 255

make -j install-strip MAKEINFO=true

GCV=$(cat ../gcc/BASE-VER | cut -d'.' -f 1)

cd $CUR/out/bin

for a in cpp g++ gcc gcc-ar gcc-nm gcc-ranlib gcov
do
TA=${a}-$GCV
TB=${TARGET}-${a}-$GCV
if [ -e $a ] && [ ! -e ${TA} ] ; then
ln -s ${a} ${TA}
fi
if [ -e ${TARGET}-$a ] && [ ! -e ${TB} ]; then
ln -s ${TARGET}-$a ${TB}
fi
done

echo current utc time 4 is $(date -u)
TME=$(date +%s)
TMT0=$((($TMM-$TMS)/60))
TMT1=$((($TME-$TMM)/60))
TMA=$(($TMT0+$TMT1))
echo "part 1 took $TMT0 min, part 2 took $TMT1 min, which sum to $TMA min together!"

cd $CUR

mv out $TARGET
tar -I 'bzip2 -9' -cf $TARGET-cross.tb2 $TARGET
ln -s $TARGET out || exit 0
