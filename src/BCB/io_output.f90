module io_write_bc_mod
  use, intrinsic :: iso_fortran_env, only : I4 => int32, R8 => real64
  use Lib_ORION_data
  use IR_Precision
  use global_mod, only: outpath
  implicit none
  private
  public:: write_ig_bc
  public:: write_sp_bc
  public:: write_dp_bc

  integer:: unitfile

  contains
  
  subroutine write_ig_bc(name,blk,level)
    use bc_block_mod, only: BC_block
    use grid_mod, only: fmn2ijk, mesh_cfg
    implicit none
    character(len=*), intent(in) :: name
    type(BC_block),   intent(in) :: blk(:)
    integer, intent(in)          :: level
    character(len=len(name))     :: name_
    integer                      :: i, j, s, p, b, f, m, n, mend(6), nend(6)
    integer                      :: Ai, Aj, Ak, ii, jj, kk
    integer                      :: print_id
    logical                      :: match
    character(len=12)            :: rec_fmt
    integer :: ia   ! first alpha/beta slot of the record (0: none)
    integer :: nid  ! leading model-id fields of a 504-506 payload (read as INTEGER by MOSE)

    call execute_command_line('mkdir -p '//trim(outpath))

    if (trim(name)=='') then
      name_ = name
    else
      name_ = trim(name)//'-'
    endif

    match = .false.
    do b = 1, size(blk)
      do p = 1, size(blk(b)%associated_phase(:))
        if (trim(name) == trim(blk(b)%associated_phase(p)%name)) match = .true.
      enddo
    enddo

    if (match) then
      if (level > 1) then
        open(newunit=unitfile,FILE=outpath//trim(name_)//'bc'//trim(str(.true.,level))//'.txt', &
             action='write',status='replace')
      else
        open(newunit=unitfile,FILE=outpath//trim(name_)//'bc.txt',action='write',status='replace')
      endif
    else
      return
    endif

    do b = 1, size(blk)
      match = .false.
      do p = 1, size(blk(b)%associated_phase(:))
        if (trim(name) == trim(blk(b)%associated_phase(p)%name)) match = .true.
      enddo
      if (.not.match) cycle
      mend(1:2) = blk(b)%dim(2); nend(1:2) = blk(b)%dim(3)
      mend(3:4) = blk(b)%dim(1); nend(3:4) = blk(b)%dim(3)
      mend(5:6) = blk(b)%dim(1); nend(5:6) = blk(b)%dim(2)
      do f = 1, blk(b)%nfaces
        do n = 1, nend(f)
          do m = 1, mend(f)

            associate ( this => blk(b)%face(f)%center(m,n)%bc )

            call fmn2ijk(f,m,n,blk(b)%dim(1),blk(b)%dim(2),blk(b)%dim(3),Ai,Aj,Ak)

            if (this % gp_id/=0) then
              print_id = this % gp_id
            else
              print_id = this % ig_id
            endif

            if     (mesh_cfg%meshType==-1) then
              write(unitfile,'(4I8)') blk(b) % id, Ai, f, print_id
            elseif (mesh_cfg%meshType==-2) then
              write(unitfile,'(5I8)') blk(b) % id, Ai, Aj, f, print_id
            else
              write(unitfile,'(6I8)') blk(b) % id, Ai, Aj, Ak, f, print_id
            endif

            select case (this % gp_id)
            case(101, 103, 201)
              do i = 1, this % ci_n
                write(unitfile,'(I8)',advance='no') this % ci_properties(i)
              enddo
              do i = 1, size(this % connection)
                write(unitfile,'(I8)',advance='no') this % connection(i)
              enddo
              ! Multi-solver interface: trailing wall roughness (3-D records only), ES24.16 like
              ! every other numeric field of a record
              if (this % gp_id==103 .and. mesh_cfg%meshType>0) &
                write(unitfile,'(ES24.16)',advance='no') this % ci_ks
              write(unitfile,'(A)') ''

            case(102, 104)
              ! Multi-solver chimera interface: the same trailing wall roughness as a 103,
              ! at the end of the donor-count line (3-D records only)
              if (this % gp_id==104 .and. mesh_cfg%meshType>0) then
                call write_chimera(blk(b)%face(f), f, Ai, Aj, Ak, this % ci_ks)
              else
                call write_chimera(blk(b)%face(f), f, Ai, Aj, Ak)
              endif

            end select

            select case (print_id)
            ! 300-series -> wall | 500-series -> Special boundary conditions (manifold, GSI)
            ! BC 501 (manifold): the group id and the role of the face (1 outlet, 2 inlet), two integers that the
            ! solvers read as integers, then K, rf, mdot-ratio, p0-ratio, dh0 of the group (builder_500)
            case(501)
              write(unitfile,'(2(I8,A1),5(ES24.16,A1))') nint(this % ig_properties(1)), ',', &
                nint(this % ig_properties(2)), ',', (this % ig_properties(i), ',', i = 3, 7)
            case(301:309, 502:506)
              ! BC 504/505/506: MOSE reads the leading ids (504 pyrolysis model, 505 surface reactions, 506 pyrolysis-gas
              ! table and surface reactions) list-directed
              ! into integers: they are written as integers like the 501 payload (gfortran refuses
              ! "0.100000E+01" for an integer item: iostat 5010, ids left 0)
              nid = 0
              if (print_id == 504 .or. print_id == 505) nid = 1
              if (print_id == 506) nid = 2
              do i = 1, this % ig_n
                if (i <= nid) then
                  write(unitfile,'(I8,A1)',advance='no') nint(this % ig_properties(i)),','
                else
                  write(unitfile,'(ES24.16,A1)',advance='no') this % ig_properties(i),','
                endif
              enddo
              write(unitfile,'(A)') ''
            
            ! 400-series -> inlet/outlet with time variation
            case(401:421)
              ! Every numeric field is written ES24.16 (17 significant digits: the exact round trip of an
              ! IEEE double; MOSE and Q2D read the records list-directed). BC 420 needs it: psub, psup, g
              ! are compared by the solver kernels with states recomputed from T0, p0 and massf to 1e-9.
              rec_fmt = '(ES24.16,A1)'
              ! The 'normal' token (angle not given: the solver injects along the face normal) is
              ! written only in the alpha/beta slots of the records that carry them, i.e. after the
              ! two leading scalars of 401-404 and 408 and the three of 405 and 407; every other
              ! field (turbulence tails included) is written as a number whatever its value.
              select case (print_id)
              case (405, 407);     ia = 4
              case (401:404, 408); ia = 3
              case default;        ia = 0
              end select
              do i = 1, this % ig_n
                if (this % IG_time(i)) then
                  write(unitfile,'(X,A,A1)',advance='no') trim(this % IG_time_file(i)),','
                elseif (ia > 0 .and. (i == ia .or. i == ia + 1) .and. this % ig_properties(i) > 1e10) then
                  write(unitfile,'(A16)',advance='no') 'normal,'
                else
                  write(unitfile,rec_fmt,advance='no') this % ig_properties(i),','
                endif
              enddo
              write(unitfile,'(A)') ''
              
            end select

            endassociate

          enddo
        enddo
      enddo
    enddo

    close(unitfile)

  end subroutine write_ig_bc


  subroutine write_sp_bc(name,blk,level)
    use bc_block_mod, only: BC_block
    use grid_mod, only: fmn2ijk, mesh_cfg
    implicit none
    character(len=*), intent(in) :: name
    type(BC_block),   intent(in) :: blk(:)
    integer, intent(in)          :: level
    character(len=len(name))     :: name_
    integer                      :: i, j, s, p, b, f, m, n, mend(6), nend(6)
    integer                      :: Ai, Aj, Ak, ii, jj, kk
    integer                      :: print_id
    logical                      :: match

    call execute_command_line('mkdir -p '//trim(outpath))

    if (trim(name)=='') then
      name_ = name
    else
      name_ = trim(name)//'-'
    endif

    match = .false.
    do b = 1, size(blk)
      do p = 1, size(blk(b)%associated_phase(:))
        if (trim(name) == trim(blk(b)%associated_phase(p)%name)) match = .true.
      enddo
    enddo

    if (match) then
      if (level > 1) then
        open(newunit=unitfile,FILE=outpath//trim(name_)//'bc'//trim(str(.true.,level))//'.txt', &
             action='write',status='replace')
      else
        open(newunit=unitfile,FILE=outpath//trim(name_)//'bc.txt',action='write',status='replace')
      endif
    else
      return
    endif

    do b = 1, size(blk)
      match = .false.
      do p = 1, size(blk(b)%associated_phase(:))
        if (trim(name) == trim(blk(b)%associated_phase(p)%name)) match = .true.
      enddo
      if (.not.match) cycle
      mend(1:2) = blk(b)%dim(2); nend(1:2) = blk(b)%dim(3)
      mend(3:4) = blk(b)%dim(1); nend(3:4) = blk(b)%dim(3)
      mend(5:6) = blk(b)%dim(1); nend(5:6) = blk(b)%dim(2)
      do f = 1, blk(b)%nfaces
        do n = 1, nend(f)
          do m = 1, mend(f)

            associate ( this => blk(b)%face(f)%center(m,n)%bc )

            call fmn2ijk(f,m,n,blk(b)%dim(1),blk(b)%dim(2),blk(b)%dim(3),Ai,Aj,Ak)

            if (this % gp_id/=0) then
              print_id = this % gp_id
            else
              print_id = this % sp_id
            endif
            ! Coupled ablating wall: a 103 cell whose connection section asked for it (ablating = T) is the FUSS
            ! side of the interface (check_coupled_ablating has refused every other outcome of the request)
            if (this % gp_id == 103 .and. this % sp_id == 307) print_id = 307

            if     (mesh_cfg%meshType==-1) then
              write(unitfile,'(4I8)') blk(b) % id, Ai, f, print_id
            elseif (mesh_cfg%meshType==-2) then
              write(unitfile,'(5I8)') blk(b) % id, Ai, Aj, f, print_id
            else
              write(unitfile,'(6I8)') blk(b) % id, Ai, Aj, Ak, f, print_id
            endif

            select case (this % gp_id)
            ! 100-series -> connection | 200-series -> periodic
            case(101, 103, 201)
              do i = 1, this % ci_n
                write(unitfile,'(I8)',advance='no') this % ci_properties(i)
              enddo
              do i = 1, size(this % connection)
                write(unitfile,'(I8)',advance='no') this % connection(i)
              enddo
              ! 307: the 103 integers, then Tinf and the B' table on the same line (FUSS reads 11 values)
              if (print_id == 307) call write_sp_values(this)
              write(unitfile,'(A)') ''

            case(102, 104)
              call write_chimera(blk(b)%face(f), f, Ai, Aj, Ak)

            end select

            select case (print_id)
            ! 300-series -> wall (a 307 has written its values on the connection line above)
            case(301:306, 308:309)
              call write_sp_values(this)
              write(unitfile,'(A)') ''
              
            end select

            endassociate

          enddo
        enddo
      enddo
    enddo

    close(unitfile)

  end subroutine write_sp_bc


  !> The values of a solid-phase wall record on the current line, each followed by a comma: a real (ES24.16),
  !> or a file name written bare where sp_time is set: the time file of 301/302, the B' table and the env
  !> table of 306, the B' table of 307. Before 306 only the one-value time-file records set sp_time (sp_n = 1,
  !> sp_time(1) = T), which are written as they were.
  subroutine write_sp_values(bc)
    use bc_mod, only: bc_t
    implicit none
    type(bc_t), intent(in) :: bc
    integer                :: i

    do i = 1, bc % sp_n
      if (allocated(bc % sp_time)) then
        if (bc % sp_time(i)) then
          write(unitfile,'(X,A,A1)',advance='no') trim(bc % sp_time_file(i)),','
          cycle
        endif
      endif
      write(unitfile,'(ES24.16,A1)',advance='no') bc % sp_properties(i),','
    enddo

  end subroutine write_sp_values


  subroutine write_dp_bc(name,blk,level)
    use bc_block_mod, only: BC_block
    use grid_mod, only: fmn2ijk, mesh_cfg
    implicit none
    character(len=*), intent(in) :: name
    type(BC_block),   intent(in) :: blk(:)
    integer, intent(in)          :: level
    character(len=len(name))     :: name_
    integer                      :: i, j, b, mm, p, f, m, n, mend(6), nend(6), pCD
    integer                      :: print_id
    integer                      :: Ai, Aj, Ak, ii, jj, kk
    integer                      :: k, ks
    logical                      :: match

    call execute_command_line('mkdir -p '//trim(outpath))

    if (trim(name)=='') then
      name_ = name
    else
      name_ = trim(name)//'-'
    endif

    ! Exact phase-name match (a substring test would let 'part' claim 'partL')
    match = .false.
    do b = 1, size(blk)
      do p = 1, size(blk(b)%associated_phase(:))
        if (trim(name) == trim(blk(b)%associated_phase(p)%name)) match = .true.
      enddo
    enddo

    if (match) then
      if (level > 1) then
        open(newunit=unitfile,FILE=outpath//trim(name_)//'bc'//trim(str(.true.,level))//'.txt', &
             action='write',status='replace')
      else
        open(newunit=unitfile,FILE=outpath//trim(name_)//'bc.txt',action='write',status='replace')
      endif
    else
      return
    endif

    do b = 1, size(blk)
      match = .false.
      do p = 1, size(blk(b)%associated_phase(:))
        if (trim(name) == trim(blk(b)%associated_phase(p)%name)) then
          match = .true.
          pCD = p
        endif
      enddo
      if (.not.match) cycle
      mend(1:2) = blk(b)%dim(2); nend(1:2) = blk(b)%dim(3)
      mend(3:4) = blk(b)%dim(1); nend(3:4) = blk(b)%dim(3)
      mend(5:6) = blk(b)%dim(1); nend(5:6) = blk(b)%dim(2)
      do mm = 1, blk(b)%associated_phase(pCD)%material%n
        do p = 1, blk(b)%associated_phase(pCD)%material%npCP(mm)
          do f = 1, blk(b)%nfaces
            do n = 1, nend(f)
              do m = 1, mend(f)

                associate ( this => blk(b)%face(f)%center(m,n)%bc )

                call fmn2ijk(f,m,n,blk(b)%dim(1),blk(b)%dim(2),blk(b)%dim(3),Ai,Aj,Ak)

                ! Slot of THIS phase on this cell (exact name match); k = 0 when the cell
                ! carries none (keyword BCs: null/connection/axisymmetric/... return before
                ! the phase-specific build).
                k = 0
                if (allocated(this % dp)) then
                  do ks = 1, size(this % dp)
                    if (trim(this % dp(ks) % phase_name) == trim(name)) k = ks
                  enddo
                endif

                if (this % gp_id/=0) then
                  print_id = this % gp_id
                  ! Axis override ([<face>] <phase>-type = outlet | symmetry): this phase's file
                  ! carries 400 or 300 where the gas file keeps 200. No payload in either case.
                  if (k > 0) then
                    if (this % gp_id == 200 .and. (this % dp(k) % id == 400 .or. this % dp(k) % id == 300)) &
                      print_id = this % dp(k) % id
                    ! Manifold: the fluid's file keeps 501, a dispersed phase's carries its slot's 300 (builder_500)
                    if (this % gp_id == 501) print_id = this % dp(k) % id
                  endif
                elseif (k > 0) then
                  print_id = this % dp(k) % id
                else
                  print_id = 0
                endif

                if     (mesh_cfg%meshType==-1) then
                  write(unitfile,'(4I8)') blk(b) % id, Ai, f, print_id
                elseif (mesh_cfg%meshType==-2) then
                  write(unitfile,'(5I8)') blk(b) % id, Ai, Aj, f, print_id
                else
                  write(unitfile,'(6I8)') blk(b) % id, Ai, Aj, Ak, f, print_id
                endif

                select case (this % gp_id)
                ! 100-series -> connection | 200-series -> periodic
                case(101, 201)
                  do i = 1, this % ci_n
                    write(unitfile,'(I8)',advance='no') this % ci_properties(i)
                  enddo
                  do i = 1, size(this % connection)
                    write(unitfile,'(I8)',advance='no') this % connection(i)
                  enddo
                  write(unitfile,'(A)') ''
              
                case(102)
                  call write_chimera(blk(b)%face(f), f, Ai, Aj, Ak)

                end select

                ! The header carries a single id (print_id = gp_id if /=0, else the slot id);
                ! the data line must match it. When gp_id/=0 the cell is presented as a
                ! connection/periodic (its line was written above), so a coincident DP
                ! injection (e.g. an srm face on a block interface) must NOT also emit a
                ! dp line -- the solver keys off the header id and would desync otherwise.
                if (this % gp_id == 0 .and. k > 0) then
                select case (this % dp(k) % id)
                ! 400-series -> inlet/outlet (411, 413: 401, 403 with delta in field 2)
                case(401:403, 411, 413)
                  do i = 1, size(this % dp(k) % properties,3)
                    ! Only the direction slots (3 = alphap, 4 = betap) carry the huge() "unset"
                    ! sentinel (config.f90) and print as 'normal,' -- mirrors write_ig_bc.
                    ! Any other value (Tp = 2300 K, gp or Vp above 1e3, ...) prints as a number.
                    if ((i == 3 .or. i == 4) .and. this % dp(k) % properties(mm,p,i) > 1e10_R8) then
                      write(unitfile,'(A16)',advance='no') 'normal,'
                    else
                      write(unitfile,'(ES24.16)',advance='no') this % dp(k) % properties(mm,p,i)
                    endif
                  enddo
                  write(unitfile,'(X,A)',advance='no') trim(this % dp(k) % distribution(mm,p))
                  write(unitfile,'(ES24.16)',advance='no') this % dp(k) % ds(mm,p)
                  ! 401, 411: G, the sum of gp over the 402/403/413 records of the cell (mix_dp_inlets), after ds
                  if (this % dp(k) % id == 401 .or. this % dp(k) % id == 411) &
                    write(unitfile,'(ES24.16)',advance='no') this % dp(k) % g_fixed
                  write(unitfile,'(A)') ''

                end select
                endif

                endassociate
              enddo
            enddo
          enddo
        enddo
      enddo
    enddo

  end subroutine write_dp_bc


  !> Chimera payload: the donor-count line, then one line per donor. ks, when given, is
  !> written at the end of the donor-count line (wall roughness of a 104 interface).
  subroutine write_chimera(face, f, Ai, Aj, Ak, ks)
    use bc_block_mod, only: obj_face
    implicit none
    type(obj_face), intent(in) :: face
    integer,        intent(in) :: f, Ai, Aj, Ak
    real(R8), optional, intent(in) :: ks
    ! Local
    integer :: g, ii, jj, kk, i, j, nchi

    do g = 1, 2
      select case(f)
        case(1)
          ii = Ai-g; jj = Aj; kk = Ak
        case(2)
          ii = Ai+g; jj = Aj; kk = Ak
        case(3)
          jj = Aj-g; ii = Ai; kk = Ak
        case(4)
          jj = Aj+g; ii = Ai; kk = Ak
        case(5)
          kk = Ak-g; ii = Ai; jj = Aj
        case(6)
          kk = Ak+g; ii = Ai; jj = Aj
      end select     

      nchi = 0
      if (allocated(face%cell(ii,jj,kk)%chimerainfo)) then
        nchi = size(face%cell(ii,jj,kk)%chimerainfo,1)
      endif
      write(unitfile,'(I8)',advance='no') nchi
    
    enddo

    if (present(ks)) write(unitfile,'(ES24.16)',advance='no') ks
    write(unitfile,'(A)') ''

    do g = 1, 2
      select case(f)
        case(1)
          ii = Ai-g; jj = Aj; kk = Ak
        case(2)
          ii = Ai+g; jj = Aj; kk = Ak
        case(3)
          jj = Aj-g; ii = Ai; kk = Ak
        case(4)
          jj = Aj+g; ii = Ai; kk = Ak
        case(5)
          kk = Ak-g; ii = Ai; jj = Aj
        case(6)
          kk = Ak+g; ii = Ai; jj = Aj
      end select     

      if (.not.allocated(face%cell(ii,jj,kk)%chimerainfo)) cycle
      do i = 1, size(face%cell(ii,jj,kk)%chimerainfo,1)
        write(unitfile,'(4I8)',advance='no') (nint(face%cell(ii,jj,kk)%chimerainfo(i,j)),j=1,4)
        write(unitfile,'(ES24.16)') face%cell(ii,jj,kk)%chimerainfo(i,5)
      enddo
    
    enddo

  end subroutine write_chimera

end module io_write_bc_mod
