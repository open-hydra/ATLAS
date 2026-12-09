module config_stb_mod
  use iso_fortran_env, only: R8 => real64
  use finer,           only: file_ini
  use global_mod,      only: llen
  use registry_mod,    only: registry_t
  use config_shared_mod

  implicit none
  private

  type, public :: config_source_t
    logical             :: has_value = .false.
    logical             :: has_file = .false.
    logical             :: has_direction = .false.
    real(R8)            :: value = 0.0_R8
    character(len=llen) :: file = ''
    character(len=20)   :: direction = ''
    logical             :: has_remap = .false.
    character(len=16)   :: remap = 'covered'   ! 3D field: covered (power of the touched donor cells) or fraction
  end type config_source_t

  type, public :: config_t
    character(len=16)     :: var_type = ''
    type(config_source_t) :: var
  end type config_t

  type, public :: config_area_variation_t
    logical             :: has_profile = .false.
    character(len=llen) :: file = ''
    character(len=20)   :: direction = ''
  end type config_area_variation_t

  public :: load_var_config
  public :: load_area_variation_config
  public :: write_stb_registry_markdown

contains

  ! Load variable configuration for a single STB block from INI file
  subroutine load_var_config(section_name, sini, name, cfg)
    implicit none
    character(*),   intent(in)  :: section_name
    type(file_ini), intent(in)  :: sini
    character(*),   intent(in)  :: name
    type(config_t), intent(out) :: cfg
    integer :: error

    ! Default initialization
    cfg%var_type = ''
    cfg%var%has_value = .false.
    cfg%var%has_file = .false.
    cfg%var%has_direction = .false.
    cfg%var%value = 0.0_R8
    cfg%var%file = ''
    cfg%var%direction = ''
    cfg%var%has_remap = .false.
    cfg%var%remap = 'covered'

    call sini%get(section_name=section_name, option_name='direction', val=cfg%var%direction, error=error)
    cfg%var%has_direction = (error == 0 .and. len_trim(cfg%var%direction) > 0)

    call sini%get(section_name=section_name, option_name=trim(name)//'-file', val=cfg%var%file, error=error)
    cfg%var%has_file = (error == 0)

    call sini%get(section_name=section_name, option_name=trim(name), val=cfg%var%value, error=error)
    cfg%var%has_value = (error == 0)

    call sini%get(section_name=section_name, option_name=trim(name)//'-remap', val=cfg%var%remap, error=error)
    cfg%var%has_remap = (error == 0)
    if (.not. cfg%var%has_remap) cfg%var%remap = 'covered'

  end subroutine load_var_config

  ! Load area variation configuration for a single STB block from INI file
  subroutine load_area_variation_config(section_name, sini, cfg)
    use input_keys_mod, only: input_keys_check_section
    implicit none
    character(*), intent(in) :: section_name
    type(file_ini), intent(inout) :: sini
    type(config_area_variation_t), intent(out) :: cfg

    integer :: error

    ! every block passes here first (build_area_variation precedes build_st)
    call input_keys_check_section(sini, section_name, 'block')
    call check_direction_value(sini, section_name)
    cfg%has_profile = .false.
    cfg%file = ''
    cfg%direction = ''

    call sini%get(section_name=section_name, option_name='x-areavariation', &
                  val=cfg%file, error=error)
    if (error == 0 .and. len_trim(cfg%file) > 0) then
      cfg%has_profile = .true.
      cfg%direction = 'x'
      return
    endif

    call sini%get(section_name=section_name, option_name='y-areavariation', &
                  val=cfg%file, error=error)
    if (error == 0 .and. len_trim(cfg%file) > 0) then
      cfg%has_profile = .true.
      cfg%direction = 'y'
      return
    endif

    call sini%get(section_name=section_name, option_name='r-areavariation', &
                  val=cfg%file, error=error)
    if (error == 0 .and. len_trim(cfg%file) > 0) then
      cfg%has_profile = .true.
      cfg%direction = 'r'
      return
    endif

    call sini%get(section_name=section_name, option_name='theta-areavariation', &
                  val=cfg%file, error=error)
    if (error == 0 .and. len_trim(cfg%file) > 0) then
      cfg%has_profile = .true.
      cfg%direction = 't'
      return
    endif
  end subroutine load_area_variation_config

  ! Generate STB registry documentation (Markdown format, registry-based like ICB)
  subroutine write_stb_registry_markdown(filename, keys_only)
    use input_keys_mod, only: input_keys_snapshot
    implicit none
    character(*), intent(in), optional :: filename
    logical, intent(in), optional      :: keys_only   ! .true.: snapshot the keys for input_keys_mod, no file

    type(registry_t) :: stb_registry
    type(atlas_parameters_t), target :: atlas_cfg
    type(config_source_t), target :: qvol_cfg
    character(len=llen) :: fileout
    character(len=32), target :: var_name
    character(len=32), target :: direction
    character(len=32), target :: remap

    ! Initialize registry and defaults
    atlas_cfg%input_file = 'input.ini'
    atlas_cfg%ic_format = 'tec'
    var_name = 'qvol'
    direction = ''
    remap = 'covered'
    qvol_cfg%value = 0.0_R8
    qvol_cfg%file = ''
    qvol_cfg%direction = ''

    ! Add common/global registry entries
    call add_atlas_registry_entries(stb_registry, 'STB', atlas_cfg)

    ! Add STB-specific block entries
    call add_stb_block_entries()

    ! Add qvol source entries
    call add_source_entries('STB-Block*', 'qvol', qvol_cfg, 'Volumetric heat source')

    ! Write markdown output
    if (present(filename)) then
      fileout = filename
    else
      fileout = 'stb-input.md'
    endif

    call input_keys_snapshot(stb_registry, 'STB')
    if (present(keys_only)) then
      if (keys_only) return
    endif

    call stb_registry%generate_markdown(trim(fileout), 'ATLAS STB Input Parameters')

  contains

    subroutine add_stb_block_entries()
      call stb_registry%add('STB-Block*', 'direction', direction, '', &
                           'Direction for 1D profiles: x,y,z,r,t or combinations (a combination is read along its first'// &
                           ' letter by priority x > y > z > r > t, with a WARNING); not given for a 3D field.', &
                           '', .false.)
      call stb_registry%add('STB-Block*', 'x-areavariation', qvol_cfg%file, '', &
                           'Area profile file for x-directed variation.', '', .false.)
      call stb_registry%add('STB-Block*', 'y-areavariation', qvol_cfg%file, '', &
                           'Area profile file for y-directed variation.', '', .false.)
      call stb_registry%add('STB-Block*', 'r-areavariation', qvol_cfg%file, '', &
                           'Area profile file for radial variation.', '', .false.)
      call stb_registry%add('STB-Block*', 'theta-areavariation', qvol_cfg%file, '', &
                           'Area profile file for azimuthal variation (degrees in file).', '', .false.)
    end subroutine add_stb_block_entries

    subroutine add_source_entries(section, base_name, source_cfg, description)
      character(*), intent(in) :: section, base_name, description
      type(config_source_t), target, intent(inout) :: source_cfg
      character(len=64) :: file_key

      file_key = trim(base_name)//'-file'

      call stb_registry%add(section, trim(base_name), source_cfg%value, '0.0', &
                           'Uniform '//trim(description)//' value.', '', .false.)
      call stb_registry%add(section, trim(file_key), source_cfg%file, '', &
                           'File of the '//trim(description)//': a two-column 1D profile (coordinate value) read along'// &
                           ' direction, or, without direction, a 3D Tecplot field on another mesh (cell-centred variable'// &
                           ' power, W per cell, or qvol, W/m3) remapped conservatively onto the block.', '', .false.)
      call stb_registry%add(section, trim(base_name)//'-remap', remap, 'covered', &
                           'Rule of the 3D remap: covered gives the whole power of a donor cell to the part the blocks'// &
                           ' cover (the power of every touched donor cell is conserved: a field with no power outside'// &
                           ' the blocks); fraction gives the volume fraction of it (the blocks are a part, e.g. a'// &
                           ' symmetry sector, of a field with power outside them).', 'covered<br>fraction', .false.)
    end subroutine add_source_entries

  end subroutine write_stb_registry_markdown

  !> direction (coordinate of a qvol profile): the letters x, y, z, r, t or a combination of them.
  !> Checked when the block section is first read, before any product of the block is written.
  subroutine check_direction_value(sini, section_name)
    use finer, only: file_ini
    implicit none
    type(file_ini),   intent(in) :: sini
    character(len=*), intent(in) :: section_name
    character(len=64) :: d
    integer :: error
    call sini%get(section_name=section_name, option_name='direction', val=d, error=error)
    if (error /= 0) return
    if (len_trim(d) == 0 .or. verify(trim(d), 'xyzrt') /= 0) then
      write(*,'(A)') "[ERROR] key direction of section ["//trim(section_name)//"] (or [STB-Block*]): value '"// &
        trim(d)//"' not allowed (allowed: the letters x, y, z, r, t or a combination of them)"
      stop 1
    endif
  end subroutine check_direction_value

end module config_stb_mod
