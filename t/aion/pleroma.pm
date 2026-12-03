use common::sense; use open qw/:std :utf8/;  use Carp qw//; use Cwd qw//; use File::Basename qw//; use File::Find qw//; use File::Slurper qw//; use File::Spec qw//; use File::Path qw//; use Scalar::Util qw//;  use Test::More 0.98;  BEGIN { 	$SIG{__DIE__} = sub { 		my ($msg) = @_; 		if(ref $msg) { 			$msg->{STACKTRACE} = Carp::longmess "?" if "HASH" eq Scalar::Util::reftype $msg; 			die $msg; 		} else { 			die Carp::longmess defined($msg)? $msg: "undef" 		} 	}; 	 	my $t = File::Slurper::read_text(__FILE__); 	 	my @dirs = File::Spec->splitdir(File::Basename::dirname(Cwd::abs_path(__FILE__))); 	my $project_dir = File::Spec->catfile(@dirs[0..$#dirs-2]); 	my $project_name = $dirs[$#dirs-2]; 	my @test_dirs = @dirs[$#dirs-2+2 .. $#dirs];  	$ENV{TMPDIR} = $ENV{LIVEMAN_TMPDIR} if exists $ENV{LIVEMAN_TMPDIR};  	my $dir_for_tests = File::Spec->catfile(File::Spec->tmpdir, ".liveman", $project_name, join("!", @test_dirs, File::Basename::basename(__FILE__))); 	 	File::Find::find(sub { chmod 0700, $_ if !/^\.{1,2}\z/ }, $dir_for_tests), File::Path::rmtree($dir_for_tests) if -e $dir_for_tests; 	File::Path::mkpath($dir_for_tests); 	 	chdir $dir_for_tests or die "chdir $dir_for_tests: $!"; 	 	push @INC, "$project_dir/lib", "lib"; 	 	$ENV{PROJECT_DIR} = $project_dir; 	$ENV{DIR_FOR_TESTS} = $dir_for_tests; 	 	while($t =~ /^#\@> (.*)\n((#>> .*\n)*)#\@< EOF\n/gm) { 		my ($file, $code) = ($1, $2); 		$code =~ s/^#>> //mg; 		File::Path::mkpath(File::Basename::dirname($file)); 		File::Slurper::write_text($file, $code); 	} }   use String::Diff qw//; use Data::Dumper qw//; use Term::ANSIColor qw//;  my $white = Term::ANSIColor::color('BRIGHT_WHITE'); my $red = Term::ANSIColor::color('BRIGHT_RED'); my $green = Term::ANSIColor::color('BRIGHT_GREEN'); my $reset = Term::ANSIColor::color('RESET'); my @diff = ( 	remove_open => "$white\[$red", 	remove_close => "$white]$reset", 	append_open => "$white\{$green", 	append_close => "$white}$reset", );  sub _string_diff { 	my ($got, $expected, $chunk) = @_; 	$got = substr($got, 0, length $expected) if $chunk == 1; 	$got = substr($got, -length $expected) if $chunk == -1; 	String::Diff::diff_merge($got, $expected, @diff) }  sub _struct_diff { 	my ($got, $expected) = @_; 	String::Diff::diff_merge( 		Data::Dumper->new([$got], ['diff'])->Indent(0)->Useqq(1)->Dump, 		Data::Dumper->new([$expected], ['diff'])->Indent(0)->Useqq(1)->Dump, 		@diff 	) }  # package Aion::Pleroma;
# # Контейнер для эонов (сервисов)
# 
# use common::sense;
# 
# use Aion::Annotation::Reader;
# use List::Util qw/pairmap/;
# 
# use Aion;
# 
# BEGIN {
# 	subtype 'EonIni', as HashRef[
# 		Dict[
# 			class => Option[PackageName],
# 			method => Option[Str],
# 			arguments => Option[HashRef | ArrayRef],
# 			calls => Option[Len[1, '+inf']],
# 		],
# 	];
# }
# 
# use Aion::Env AION_PLEROMA_AUTOWARE => (default => 1);
# use Aion::Env::Etc EON => (isa => EonIni, default => {}, key => 'aion.eon');
# 
# # Конфигурация: ключ => хеш-описание эона {class, arguments, calls}
# has pleroma => (is => 'ro?!', isa => HashRef, default => sub {
# 	my ($self) = @_;
# 
# 	$self->{pleroma} = my $pleroma = EON;
# 	$pleroma->{'Aion::Pleroma'} = {};
# 
# 	my $reader = Aion::Annotation::Reader->new('eon');
# 	while(<$reader>) {
# 		$self->autoware({
# 			$_->{annotation} ne $_->{pkg}? (class => $_->{pkg}): (),
# 			$_->{name} ne 'new'? (method => $_->{name}): (),
# 		}, $_->{annotation});
# 	}
# 	
# 	$pleroma
# });
# 
# # Совокупность порождённых эонов-сервисов
# has eon => (is => 'ro', isa => HashRef[Object], lazy => 0, default => sub { +{'Aion::Pleroma' => shift} });
# 
# # Получить эон из контейнера
# sub get {
# 	my ($self, $key) = @_;
# 	
# 	my $eon = $self->{eon}{$key};
# 	return $eon if $eon;
# 	
# 	my $ini = $self->pleroma->{$key};
# 	if(!$ini) {
# 		if(AION_PLEROMA_AUTOWARE and $key =~ /^([\w:]+)(#\w+)?$/ and _find_pm($1)) {
# 			$self->autoware($key);
# 			$ini = $self->{pleroma}{$key};
# 		}
# 
# 		return undef unless $ini;
# 	}
# 	
# 	my ($class, $method, $arguments, $calls) = @$ini{qw/class method arguments calls/};
# 	$class //= $key;
# 	unless($class->can('new') || $class->can('does')) {
# 		my $class_path = $class;
# 		$class_path =~ s!::!/!g;
# 	 	$class_path =~ s!\z!.pm!;
# 		require $class_path unless exists $INC{$class_path};
# 	}
# 
# 	my $method = $ini->{method} // 'new';
# 	$eon = $class->$method($self->_arguments($arguments));
# 	$eon->{$_->[0]}($self->_arguments([@$_[1..$#$_]]) for @$calls;
# 	$self->{eon}{$key} = $eon;
# }
# 
# # Получить эон из контейнера или исключение, если его там нет
# sub resolve {
# 	my ($self, $key) = @_;
# 	
# 	$self->get($key) // die "$key is'nt eon!";
# }
# 
# # Добавить в плерому эон. $config — строка 'класс#метод' либо хеш (class, method, arguments, calls)
# sub autoware {
# 	my ($self, $action, $key) = @_;
# 
# 	unless(ref $action) {
# 		die "autoware: $action is'nt pkg or pkg#method!" if $action !~ /^[a-z_]\w*(?:#([a-z_]\w*))?$/i;
# 		$action = +{ $1 ne $key? (class => $1): (), $2? (method => $2): () };
# 	}
# 
# 	EonIni->{as}->validate($action, 'autoware');
# 
# 	$self->pleroma->{$key} = $action;
# 
# 	$self
# }
# 
# # Плоский список разрезолвленных аргументов
# sub _arguments {
# 	my ($self, $args) = @_;
# 	
# 	ref $args eq 'HASH'? %{$self->_resolve_args($args)}: @{$self->_resolve_args($args)};
# }
# 
# # Заменить в аргументах ссылки "@key" на эоны
# sub _resolve_args {
# 	my ($self, $args) = @_;
# 	if(ref $args eq 'ARRAY') {
# 		+[ map { $self->_resolve_value($_) } @$args ]
# 	}
# 	else {
# 		+{ map { $_ => $self->_resolve_value($args->{$_}) } keys %$args }
# 	}
# }
# 
# # Значение, начинающееся с "@", воспринимается как ссылка на эон
# sub _resolve_value {
# 	my ($self, $val) = @_;
# 	return $val unless defined $val && !ref $val && $val =~ /^@(.+)/;
# 	$self->resolve($1);
# }
# 
# # Есть ли файл такого пакета на @INC (для ветки autoware в get)
# sub _find_pm {
# 	my ($pkg) = @_;
# 	return 1 if $pkg->can('new') || $pkg->can('does');
# 	$pkg =~ s!::!/!g;
# 	$pkg =~ s!\z!.pm!;
# 	return 1 if $INC{$pkg};
# 	for my $dir (@INC) {
# 		next if ref $dir;
# 		return 1 if -e "$dir/$pkg";
# 	}
# 	''
# }
# 
# 1;
# 
# __END__
# 
# =encoding utf-8
# 
# =head1 NAME
# 
# Aion::Pleroma - container of aeons
# 
# =head1 SYNOPSIS
# 
# 	use Aion::Pleroma;
# 	
# 	my $pleroma = Aion::Pleroma->new;
# 	
# 	$pleroma->get('user') # -> undef
# 	$pleroma->resolve('user') # @-> user is'nt eon!
# 
# =head1 DESCRIPTION
# 
# Implements the dependency container pattern.
# 
# An eon is created when requesting from a container via the C<get> or C<resolve> method, or via the C<eon> aspect as a lazy C<default>. Laziness can be canceled via the C<lazy> aspect.
# 
# The container can be obtained using C<< Aion-E<gt>pleroma >>.
# 
# The configuration for creating eons is obtained from the C<PLEROMA> config and the annotation file (created by the C<Aion::Annotation> package). The annotation file can be replaced via the C<INI> config.
# 
# =head1 CONFIG
# 
# Module settings that can be set in C<.env>:
# 
# =over
# 
# =item * AION_PLEROMA_INI – annotation file. Defaults to C<etc/annotation/eon.ann>.
# 
# =item * AION_PLEROMA_AUTOWARE – load modules automatically, even if they are not specified in the configuration. Default is C<1>.
# 
# =back
# 
# =head1 EONS FROM CONFIG
# 
# You can add the C<aion.eon> key to C<etc/*.yml> with a description of additional eons. This allows you to assemble eons declaratively: specify constructor arguments (named or ordered), call methods after creation, and pass references to other eons via C<@>.
# 
# Let us describe the classes of eons.
# 
# File lib/Ex/Eon/Astronomer.pm:
# 
# 	package Ex::Eon::Astronomer;
# 	use strict; use warnings;
# 	
# 	sub new { my ($class, $name, $telescope) = @_; bless { name => $name, telescope => $telescope, seen => [] }, $class }
# 	sub name      { $_[0]{name} }
# 	sub telescope { $_[0]{telescope} }
# 	sub seen      { $_[0]{seen} }
# 	sub observe   {
# 		my ($self, $body) = @_;
# 		die "body is'nt Planet!" unless $body && $body->isa('Ex::Eon::Planet');
# 		push @{ $self->{seen} }, $body;
# 		$body
# 	}
# 	
# 	1;
# 
# File lib/Ex/Eon/Planet.pm:
# 
# 	package Ex::Eon::Planet;
# 	use common::sense;
# 	use Aion;
# 	
# 	has name       => (is => 'ro');
# 	has moons      => (is => 'ro', default => 0);
# 	has discoverer => (is => 'ro');
# 	
# 	1;
# 
# Now the configuration of the eons. The eon-scientist C<Ex::Eon::Galileo> has arguments specified in order (C<arguments> is an array), after creation the C<observe> method is called with a link to another eon (C<@Ex::Eon::Saturn>). For planets, C<arguments> is a hash, and the C<discoverer> argument refers (C<@>) to the scientist's eon.
# 
# File etc/aion/include.yml:
# 
# 	aion:
# 	  eon:
# 	    Ex::Eon::Jupiter:
# 	      class: 'Ex::Eon::Planet'
# 	      arguments:
# 	        name: 'Jupiter'
# 	        moons: 95
# 	        discoverer: '@Ex::Eon::Galileo'
# 	    Ex::Eon::Saturn:
# 	      class: 'Ex::Eon::Planet'
# 	      arguments:
# 	        name: 'Saturn'
# 	        moons: 146
# 	    Ex::Eon::Galileo:
# 	      class: 'Ex::Eon::Astronomer'
# 	      arguments: [ 'Galileo Galilei', 'refracting telescope' ]
# 	      calls:
# 	        - [observe, '@Ex::Eon::Saturn']
# 
# In the configuration, the eon C<Ex::Eon::Jupiter> is described before C<Ex::Eon::Galileo> (which it refers to via C<@>). The order of description is not important: eons are generated lazily when requested, so the C<@> link is resolved to a ready-made eon.
# 
# Let's read the configuration from C<etc/aion/include.yml> and pass it to the container.
# 
# 	use Aion::Pleroma;
# 	use Aion::Env::Etc ();
# 	
# 	my $etc = Aion::Env::Etc::parse('etc/aion/include.yml');
# 	my $pleroma = Aion::Pleroma->new(pleroma => $etc->{aion}{eon});
# 	
# 	my $jupiter = $pleroma->resolve('Ex::Eon::Jupiter');
# 	$jupiter->name    # => Jupiter
# 	$jupiter->moons   # => 95
# 	$jupiter->discoverer->name # => Galileo Galilei
# 	ref($jupiter->discoverer)  # => Ex::Eon::Astronomer
# 	
# 	my $galileo = $pleroma->resolve('Ex::Eon::Galileo');
# 	$galileo->name  # => Galileo Galilei
# 	$galileo->telescope  # => refracting telescope
# 	ref($galileo->seen->[0])  # => Ex::Eon::Planet
# 	$galileo->seen->[0]->name # => Saturn
# 
# =head2 Circular dependency
# 
# If eons refer to each other, then the container will not be able to spawn them. The cycle is calculated already when adding an eon (C<autoware>) - at the stage of assembling the configuration - and an exception with a chain of references is thrown.
# 
# 	my $cnt = Aion::Pleroma->new;
# 	$cnt->autoware({ class => 'Ex::Eon::Galileo', arguments => [ 'Galileo Galilei', 'refracting telescope' ], calls => [[ 'observe', '@Ex::Eon::Jupiter' ]] }, 'Ex::Eon::Galileo');
# 	$cnt->autoware({ class => 'Ex::Eon::Planet', arguments => { name => 'Jupiter', moons => 95, discoverer => '@Ex::Eon::Galileo' } }, 'Ex::Eon::Jupiter') # @~> Circular eon dependency: .+Ex::Eon::Jupiter
# 
# =head2 Eon description keys
# 
# Each eon in C<aion.eon> is described by a string or hash.
# 
# The line specifies the constructor C<'class#method'> (or just C<'class'>), the default method is C<new>. This is how the simplest eons are created without arguments.
# 
# The hash can contain the keys:
# 
# =over
# 
# =item * C<class> – class (package) of the eon. If not specified and the eon key is similar to the class name (C</^[\w:]+$/>), the key itself is used.
# 
# =item * C<method> – method of the constructor class. Defaults to C<new>.
# 
# =item * C<arguments> – constructor arguments:
# 
# =item * hash – named arguments (C<< new =E<gt> %hash >>);
# 
# =item * array – ordered arguments (C<< new =E<gt> @array >>).
# 
# =item * C<calls> – list of method calls after eon creation. Each call is a method name (without arguments) or an array C<[method_name, arguments...]>.
# 
# =back
# 
# An argument (or call element) value starting with C<@> is treated as a reference to another eon: C<@key> is replaced by the child eon from the container.
# 
# =head1 FEATURES
# 
# =head2 ini
# 
# Annotation file.
# 
# 	Aion::Pleroma->new->ini # => etc/annotation/eon.ann
# 
# =head2 pleroma
# 
# Configuration: key => 'class#class_method'.
# 
# File lib/Ex/Eon/AnimalEon.pm:
# 
# 	package Ex::Eon::AnimalEon;
# 	#@eon
# 	
# 	use common::sense;
# 	
# 	use Aion;
# 	 
# 	has role => (is => 'ro');
# 	
# 	#@eon ex.cat
# 	sub cat { __PACKAGE__->new(role => 'cat') }
# 	
# 	#@eon
# 	sub dog { __PACKAGE__->new(role => 'dog') }
# 	
# 	1;
# 
# File etc/annotation/eon.ann:
# 
# 	Ex::Eon::AnimalEon#,2=
# 	Ex::Eon::AnimalEon#cat,10=ex.cat
# 	Ex::Eon::AnimalEon#dog,13=Ex::Eon::AnimalEon#dog
# 
# 
# 
# 	Aion::Pleroma->new->pleroma # --> { "Ex::Eon::AnimalEon#dog" => { class => "Ex::Eon::AnimalEon", method => "dog" }, "Ex::Eon::AnimalEon" => { class => "Ex::Eon::AnimalEon", method => "new" }, "ex.cat" => { class => "Ex::Eon::AnimalEon", method => "cat" }, "Aion::Pleroma" => { class => "Aion::Pleroma", method => "new" } }
# 
# =head2 eon
# 
# The totality of generated eons.
# 
# 	my $pleroma = Aion::Pleroma->new;
# 	
# 	$pleroma->eon # --> { "Aion::Pleroma" => $pleroma }
# 	my $cat = $pleroma->resolve('ex.cat');
# 	$pleroma->eon # --> { "ex.cat" => $cat, "Aion::Pleroma" => $pleroma }
# 
# =head1 SUBROUTINES
# 
# =head2 get ($key)
# 
# Receive an eon from the container.
# 
# 	my $pleroma = Aion::Pleroma->new;
# 	$pleroma->get('') # -> undef
# 	$pleroma->get('Ex::Eon::AnimalEon#dog')->role # => dog
# 
# =head2 resolve ($key)
# 
# Get an eon from the container or an exception if it is not there.
# 
# 	my $pleroma = Aion::Pleroma->new;
# 	$pleroma->resolve('e.ibex') # @=> e.ibex is'nt eon!
# 	$pleroma->resolve('Ex::Eon::AnimalEon#dog')->role # => dog
# 
# =head2 autoware ($config, [$key])
# 
# Add an aeon to the pleroma. C<$config> – the string C<'class#method'> (or just C<'class'>) or a hash with the keys C<class>, C<method>, and optionally C<arguments>/C<calls> (see above). If C<$key> is not specified, it is output from the configuration.
# 
# File lib/Ex/Eon/AstroEon.pm:
# 
# 	package Ex::Eon::AstroEon;
# 	use common::sense;
# 	use Aion;
# 	
# 	has role => (is => 'ro', default => 'upiter');
# 	sub mars { __PACKAGE__->new(role => 'mars') }
# 	sub venus { __PACKAGE__->new(role => 'venus') }
# 	
# 	1;
# 
# 
# 
# 	my $pleroma = Aion::Pleroma->new;
# 	$pleroma->autoware('Ex::Eon::AstroEon')->get('Ex::Eon::AstroEon')->role # => upiter
# 	$pleroma->autoware('Ex::Eon::AstroEon#mars', 'ex.mars')->get('ex.mars')->role # => mars
# 	$pleroma->autoware('Ex::Eon::AstroEon#venus')->get('Ex::Eon::AstroEon#venus')->role # => venus
# 	
# 	$pleroma->autoware({class => 'Ex::Eon::AstroEon', method => 'venus'})->get('Ex::Eon::AstroEon#venus')->role # => venus
# 	
# 	$pleroma->autoware('Ex::Eon::AstroEon')->get('Ex::Eon::AstroEon')->role # => upiter
# 	$pleroma->autoware('Ex::Eon::AstroEon#mars', 'Ex::Eon::AstroEon#venus') # @-> Added eon Ex::Eon::AstroEon#venus twice, with Ex::Eon::AstroEon#mars ne Ex::Eon::AstroEon#venus
# 
# =head1 AUTHOR
# 
# Yaroslav O. Kosmina L<mailto:dart@cpan.org>
# 
# =head1 LICENSE
# 
# ⚖ B<GPLv3>
# 
# =head1 COPYRIGHT
# 
# The Aion::Pleroma module is copyright © 2025 Yaroslav O. Kosmina. Rusland. All rights reserved.

::done_testing;
